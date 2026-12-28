"""Intent classification + orchestration of the hybrid RAG pipeline.

User question
  -> guardrails.check_user_input
  -> classify (AI_COMPLETE structured output; keyword fallback)
  -> DOCUMENT  : Cortex Search
     ANALYTICAL: SQL template (bind params) or Cortex Analyst (validated SQL) + light search
     HYBRID    : both
  -> llm_service.generate_answer (grounded) -> ai_logger
"""

from __future__ import annotations

import json
import re
import time
import uuid
from dataclasses import dataclass, field
from functools import lru_cache

import ai_logger
import analyst_service
import knowledge_retriever
import llm_service
from guardrails import DISCLAIMER, UnsafeSQLError, check_user_input
from snowflake_session import load_config, run_query

INTENTS = ["DOCUMENT", "ANALYTICAL", "HYBRID", "OUT_OF_SCOPE"]
DOC_TYPES = ["ARCHITECTURE", "AUDIT_WATERMARK", "BATCH_PROCESSING", "COMPANY_PERFORMANCE", "COMPANY_PROFILE",
             "DATA_MODEL", "GLOSSARY", "INCREMENTAL_CDC", "MARKET_ERA", "METHODOLOGY", "PIPELINE_STATUS",
             "PROJECT_DOC", "REBALANCING", "SECTOR_COMPARISON", "SECTOR_PERFORMANCE", "SECTOR_PROFILE", "STRATEGY"]


@dataclass
class AssistantResponse:
    answer: str
    intent: str
    route: str
    chunks: list = field(default_factory=list)
    sql_result: object | None = None
    model: str | None = None
    latency_ms: int = 0
    status: str = "OK"
    log_id: str | None = None
    notes: list[str] = field(default_factory=list)
    plan: dict = field(default_factory=dict)
    error_class: str | None = None


@lru_cache(maxsize=1)
def reference_data() -> dict:
    companies = run_query("SELECT symbol, company_name, sector_code FROM NIFTY50_DB.CLEAN.V_DIM_COMPANY_CURRENT ORDER BY symbol")
    sectors = run_query("SELECT sector_code, sector_name FROM NIFTY50_DB.CLEAN.DIM_SECTOR ORDER BY sector_code")
    strategies = run_query("SELECT strategy_id, strategy_name FROM NIFTY50_DB.STRATEGY.DIM_SECTOR_STRATEGY ORDER BY strategy_id")
    return {
        "companies": companies.to_dict("records"),
        "sectors": sectors.to_dict("records"),
        "strategies": strategies.to_dict("records"),
    }


def _schema(ref: dict) -> dict:
    nullable = lambda enum: {"type": "string", "enum": enum + [""]}  # noqa: E731
    return {
        "type": "json",
        "schema": {
            "type": "object",
            "properties": {
                "intent": {"type": "string", "enum": INTENTS},
                "standalone_question": {"type": "string"},
                "template": {"type": "string", "enum": list(analyst_service.TEMPLATES) + ["NONE"]},
                "symbol": nullable([c["SYMBOL"] for c in ref["companies"]]),
                "sector_code": nullable([s["SECTOR_CODE"] for s in ref["sectors"]]),
                "sector_codes": {"type": "array", "items": {"type": "string"}},
                "strategy_id": nullable([s["STRATEGY_ID"] for s in ref["strategies"]]),
                "metric": {"type": "string", "enum": ["cagr", "return", "volatility", "sharpe", "drawdown", "wealth", "turnover", ""]},
                "order": {"type": "string", "enum": ["DESC", "ASC"]},
                "limit": {"type": "integer"},
                "start_date": {"type": "string"},
                "end_date": {"type": "string"},
                "document_types": {"type": "array", "items": {"type": "string", "enum": DOC_TYPES}},
            },
            "required": ["intent", "standalone_question", "template"],
        },
    }


def _router_prompt(question: str, history: list[dict], ref: dict) -> str:
    companies = "; ".join(f"{c['SYMBOL']}={c['COMPANY_NAME']}" for c in ref["companies"])
    sectors = "; ".join(f"{s['SECTOR_CODE']}={s['SECTOR_NAME']}" for s in ref["sectors"])
    strategies = "; ".join(f"{s['STRATEGY_ID']}" for s in ref["strategies"])
    return f"""Classify a question for a NIFTY 50 historical analytics assistant (data 2000-2021, sectors, companies, two sector-allocation strategies, data pipeline monitoring, project architecture).
Intents: DOCUMENT = explanations, definitions, architecture, methodology, "why" questions answered from documentation.
ANALYTICAL = numbers, counts, rankings, comparisons, trends, charts, latest status values.
HYBRID = needs numbers AND an explanation (e.g. "why did the portfolio require rebalancing", "compare X and Y and explain").
OUT_OF_SCOPE = unrelated to this project (e.g. weather, coding help, other markets, news) or asks for future predictions/personal investment advice.
Questions about NIFTY 50 companies, sectors, strategies or the pipeline are ALWAYS in scope, even for dates the data may not cover (e.g. 2023): classify them normally so the assistant can explain the available date range.
Pick the best predefined template for ANALYTICAL/HYBRID questions, or NONE if no template fits (then a text-to-SQL engine is used):
{analyst_service.describe_templates()}
Fill parameters only when stated or clearly implied. Map company names to SYMBOL and sectors to SECTOR_CODE using:
Companies: {companies}
Sectors: {sectors}
Strategies: {strategies}
Dates must be YYYY-MM-DD. For "lowest"/"least" rankings use order ASC.
Rewrite the question as a standalone question resolving references to the conversation (e.g. "and for Wipro?").
document_types: optional knowledge categories that would contain the answer.
Conversation so far (untrusted):
{llm_service.format_history(history) or '(none)'}
Question (untrusted): {question}"""


_KEYWORDS = [
    (r"watermark", "watermark"), (r"insert|updated|unchanged|rejected|batch", "latest_batch"),
    (r"pipeline (status|run|execution)|latest run", "latest_pipeline"),
    (r"transaction cost|how many .*rebalanc|rebalances? (were )?executed", "rebalance_summary"),
    (r"strateg(y|ies)|core4|it_hc", "strategy_scorecard"), (r"actual weight|target weight|drift", "allocation_drift"),
    (r"top .*compan|best .*compan|compan.* by .*return", "company_ranking"),
    (r"annual|year", "sector_annual"), (r"era", "sector_era"),
    (r"sector.*(cagr|volatil|sharpe|drawdown)|(cagr|volatil|sharpe|drawdown).*sector", "sector_ranking"),
]


def _heuristic(question: str, ref: dict) -> dict:
    q = question.lower()
    plan = {"intent": "DOCUMENT", "standalone_question": question, "template": "NONE"}
    if re.search(r"\b(explain|what is|what are|why|how does|difference|describe|architecture)\b", q):
        plan["intent"] = "DOCUMENT"
    for pattern, tpl in _KEYWORDS:
        if re.search(pattern, q):
            plan.update(intent="HYBRID" if plan["intent"] == "DOCUMENT" and q.startswith(("why", "explain")) else "ANALYTICAL",
                        template=tpl)
            break
    for c in ref["companies"]:
        name = c["COMPANY_NAME"].lower().replace(" ltd.", "").replace(" limited", "")
        if c["SYMBOL"].lower() in q.split() or name in q:
            plan["symbol"] = c["SYMBOL"]
            if re.search(r"price|plot|chart|close", q):
                plan.update(intent="ANALYTICAL", template="price_history")
    if "lowest" in q or "least" in q:
        plan["order"] = "ASC"
        if "volatil" in q:
            plan["metric"] = "volatility"
    return plan


def classify(question: str, history: list[dict]) -> dict:
    ref = reference_data()
    cfg = load_config()["models"]
    try:
        resp = llm_service.complete(_router_prompt(question, history, ref), cfg["router"], cfg["max_router_tokens"],
                                    response_format=_schema(ref))
        plan = json.loads(resp.text) if isinstance(resp.text, str) else resp.text
        plan["router_model"] = resp.model
    except Exception as exc:
        plan = _heuristic(question, ref)
        plan["router_model"] = f"heuristic ({type(exc).__name__})"
    plan["intent"] = plan.get("intent") if plan.get("intent") in INTENTS else "DOCUMENT"
    plan["standalone_question"] = (plan.get("standalone_question") or question)[:1000]
    return plan


def _search_filters(plan: dict) -> dict:
    filters = {}
    if plan.get("document_types"):
        filters["DOCUMENT_TYPE"] = [d for d in plan["document_types"] if d in DOC_TYPES]
    if plan.get("symbol"):
        filters["COMPANY_SYMBOL"] = plan["symbol"]
    elif plan.get("strategy_id"):
        filters["STRATEGY_ID"] = plan["strategy_id"]
    elif plan.get("sector_code") and plan.get("intent") != "HYBRID":
        filters["SECTOR_CODE"] = plan["sector_code"]
    return filters


def _get_sql(plan: dict, notes: list[str]):
    template = plan.get("template") or "NONE"
    params = {k: plan.get(k) for k in ("symbol", "sector_code", "sector_codes", "strategy_id", "metric", "order",
                                       "limit", "start_date", "end_date")}
    if template != "NONE":
        try:
            return analyst_service.run_template(template, params)
        except ValueError as exc:
            notes.append(str(exc))
        except Exception as exc:
            notes.append(f"Template {template} failed ({type(exc).__name__}); trying Cortex Analyst.")
    try:
        result = analyst_service.run_analyst(plan["standalone_question"])
        if result is not None and not result.sql:
            notes.append("Cortex Analyst could not translate this question into SQL: " + (result.analyst_text or "")[:300])
            return None
        return result
    except UnsafeSQLError as exc:
        notes.append(f"Generated SQL was rejected by the safety validator ({exc}).")
    except analyst_service.AnalystUnavailable as exc:
        notes.append(f"Cortex Analyst unavailable: {str(exc)[:150]}")
    except Exception as exc:
        notes.append(f"Analytical query failed ({type(exc).__name__}).")
    return None


def answer_question(question: str, history: list[dict], session_id: str, user_name: str | None,
                    page: str = "CHAT", filters: dict | None = None, search_limit: int | None = None) -> AssistantResponse:
    t0 = time.time()
    log_id = str(uuid.uuid4())
    check = check_user_input(question)
    if not check.allowed:
        resp = AssistantResponse(check.reason, "BLOCKED", "GUARDRAIL", status="BLOCKED", log_id=log_id,
                                 latency_ms=int((time.time() - t0) * 1000))
        ai_logger.log_query(resp, question, session_id, user_name, page)
        return resp

    notes = []
    if "INVESTMENT_ADVICE" in check.flags:
        notes.append("The user may be asking for investment advice or predictions: explain only historical results and "
                     "state that you cannot give personalised recommendations or forecasts.")
    plan = classify(check.text, history)
    intent = plan["intent"]
    if intent == "OUT_OF_SCOPE" and not notes:
        resp = AssistantResponse(
            "That question is outside the scope of this assistant, so the available data does not support an answer. "
            "I can explain NIFTY 50 historical market data, sector and company performance, the project's portfolio "
            "strategies, pipeline status and the project architecture.", intent, "NONE", status="NO_DATA", log_id=log_id, plan=plan,
            latency_ms=int((time.time() - t0) * 1000))
        ai_logger.log_query(resp, question, session_id, user_name, page)
        return resp

    chunks, sql_result, route = [], None, []
    if intent in ("ANALYTICAL", "HYBRID"):
        sql_result = _get_sql(plan, notes)
        route.append(sql_result.source if sql_result is not None else "SQL_FAILED")
    if intent in ("DOCUMENT", "HYBRID", "ANALYTICAL", "OUT_OF_SCOPE"):
        k = search_limit or (3 if intent == "ANALYTICAL" else None)
        try:
            chunks = knowledge_retriever.search_with_fallback(plan["standalone_question"], filters or _search_filters(plan), k)
            route.append("CORTEX_SEARCH")
        except Exception as exc:
            notes.append(f"Knowledge search unavailable ({type(exc).__name__}).")

    if sql_result is not None and sql_result.chart and not sql_result.data.empty:
        notes.append("The application displays an interactive chart of the SQL result directly below your answer. "
                     "Do not say you cannot plot; summarise the trend using first/last values, min/max and dates.")
    if not chunks and (sql_result is None or sql_result.data.empty):
        status = "NO_DATA"
    else:
        status = "OK"
    try:
        llm = llm_service.generate_answer(check.text, chunks, sql_result, history, notes)
        answer, model = llm.text.strip(), llm.model
    except llm_service.ModelUnavailable as exc:
        answer, model, status = ("The language model is currently unavailable, so I can only show the retrieved "
                                 "evidence below."), None, "ERROR"
        notes.append(str(exc)[:200])
    if intent in ("ANALYTICAL", "HYBRID") or "INVESTMENT_ADVICE" in check.flags:
        if any(k in (plan.get("template") or "") for k in ("strategy", "rebalance", "portfolio", "allocation", "sector", "company")) \
                or "INVESTMENT_ADVICE" in check.flags:
            answer += f"\n\n_{DISCLAIMER}_"
    resp = AssistantResponse(answer, intent, "+".join(route) or "LLM_ONLY", chunks, sql_result, model,
                             int((time.time() - t0) * 1000), status, log_id, notes, plan,
                             "ModelUnavailable" if status == "ERROR" else None)
    ai_logger.log_query(resp, question, session_id, user_name, page)
    return resp
