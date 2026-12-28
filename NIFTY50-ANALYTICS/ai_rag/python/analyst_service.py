"""Numerical answers: predefined parameterized SQL templates + Cortex Analyst.

Templates are the verified, deterministic path for common questions. Every
user-supplied value is passed as a bind parameter; ORDER BY columns come from
fixed whitelists. Cortex Analyst handles the long tail; its SQL is validated
by guardrails.validate_select_sql before execution.
"""

from __future__ import annotations

import json
import re
from dataclasses import dataclass, field
from typing import Callable

import pandas as pd

from guardrails import UnsafeSQLError, _explain_objects, validate_select_sql
from snowflake_session import get_session, is_streamlit_in_snowflake, load_config, run_query, run_query_capped

DB = "NIFTY50_DB"


@dataclass
class SQLResult:
    source: str  # "TEMPLATE:<name>" or "CORTEX_ANALYST"
    sql: str
    data: pd.DataFrame
    tables: list[str]
    description: str
    params: list = field(default_factory=list)
    analyst_text: str | None = None
    chart: dict | None = None  # {"type": "line"|"bar", "x": col, "y": [cols], "color": col}


@dataclass
class Template:
    name: str
    description: str
    tables: list[str]
    builder: Callable[[dict], tuple[str, list]]
    chart: dict | None = None


# ----------------------------------------------------------------------------
# Whitelists
# ----------------------------------------------------------------------------
SECTOR_METRICS = {
    "cagr": "cagr_pct", "volatility": "annualized_volatility_pct", "sharpe": "sharpe_ratio",
    "drawdown": "max_drawdown_pct", "wealth": "ending_wealth_from_100", "return": "cagr_pct",
}
COMPANY_METRICS = {
    "return": "cumulative_return_pct", "cagr": "cagr_pct", "volatility": "annualized_volatility_pct",
    "sharpe": "sharpe_ratio", "drawdown": "max_drawdown_pct", "turnover": "share_of_universe_turnover_pct",
}


def _order(direction: str | None) -> str:
    return "ASC" if str(direction).upper() == "ASC" else "DESC"


def _limit(p: dict, default: int, cap: int = 50) -> int:
    try:
        return max(1, min(int(p.get("limit") or default), cap))
    except (TypeError, ValueError):
        return default


# ----------------------------------------------------------------------------
# Template builders: return (sql, binds)
# ----------------------------------------------------------------------------
def _sector_ranking(p):
    col = SECTOR_METRICS.get((p.get("metric") or "cagr").lower(), "cagr_pct")
    return (f"""SELECT sector_code, sector_name, cagr_pct, annualized_volatility_pct, sharpe_ratio, max_drawdown_pct,
        ending_wealth_from_100, best_day_pct, worst_day_pct, start_date, end_date, trading_days
    FROM {DB}.ANALYTICS.SECTOR_SCORECARD WHERE sector_code <> 'UNMAPPED'
    ORDER BY {col} {_order(p.get('order'))} NULLS LAST LIMIT {_limit(p, 20)}""", [])


def _company_ranking(p):
    col = COMPANY_METRICS.get((p.get("metric") or "return").lower(), "cumulative_return_pct")
    sector = p.get("sector_code")
    where, binds = ("WHERE current_sector_code = ?", [sector]) if sector else ("", [])
    return (f"""SELECT overall_return_rank, symbol, company_name, sector_name, cumulative_return_pct, cagr_pct,
        annualized_volatility_pct, sharpe_ratio, max_drawdown_pct, start_date, end_date
    FROM {DB}.ANALYTICS.COMPANY_PERFORMANCE {where}
    ORDER BY {col} {_order(p.get('order'))} NULLS LAST LIMIT {_limit(p, 5)}""", binds)


def _company_performance(p):
    return (f"""SELECT symbol, company_name, sector_name, start_date, end_date, trading_days, cumulative_return_pct,
        ending_wealth_from_100, cagr_pct, annualized_volatility_pct, sharpe_ratio, max_drawdown_pct,
        share_of_universe_turnover_pct, overall_return_rank, sector_return_rank
    FROM {DB}.ANALYTICS.COMPANY_PERFORMANCE WHERE symbol = ?""", [p["symbol"]])


def _price_history(p):
    return (f"""SELECT trade_date, symbol, open_price, high_price, low_price, close_price, vwap, volume, turnover_inr,
        daily_return
    FROM {DB}.CLEAN.VW_STOCK_NORMALIZED
    WHERE symbol = ? AND NOT COALESCE(is_deleted, FALSE)
      AND trade_date BETWEEN COALESCE(TRY_TO_DATE(?), '1900-01-01'::DATE) AND COALESCE(TRY_TO_DATE(?), '9999-12-31'::DATE)
    ORDER BY trade_date""", [p["symbol"], p.get("start_date"), p.get("end_date")])


def _sector_annual(p):
    codes = [c for c in (p.get("sector_codes") or []) if c] or ["IT", "HEALTHCARE"]
    marks = ", ".join("?" for _ in codes)
    return (f"""SELECT trade_year, sector_code, sector_name, annual_return_pct, benchmark_return_pct, excess_return_pct,
        annual_volatility_pct, worst_drawdown_pct, return_rank_in_year
    FROM {DB}.ANALYTICS.SECTOR_ANNUAL_PERFORMANCE WHERE sector_code IN ({marks})
    ORDER BY trade_year, sector_code""", codes)


def _it_vs_hc_scorecard(p):
    return (f"""SELECT sector_code, sector_name, start_date, end_date, ending_wealth_from_100, cagr_pct,
        annualized_volatility_pct, sharpe_ratio, max_drawdown_pct, best_day_pct, worst_day_pct
    FROM {DB}.ANALYTICS.V_IT_VS_HEALTHCARE_SCORECARD ORDER BY sector_code""", [])


def _sector_era(p):
    sector = p.get("sector_code")
    where, binds = ("WHERE sector_code = ?", [sector]) if sector else ("WHERE sector_code <> 'UNMAPPED'", [])
    return (f"""SELECT era_id, era_name, sector_name, first_date, last_date, cagr_pct, cumulative_return_pct,
        benchmark_return_pct, annual_volatility_pct
    FROM {DB}.ANALYTICS.SECTOR_ERA_PERFORMANCE {where} ORDER BY era_id, cagr_pct DESC NULLS LAST""", binds)


def _strategy_scorecard(p):
    return (f"""SELECT strategy_id, strategy_name, start_date, end_date, ending_value, buy_hold_ending_value, cagr_pct,
        buy_hold_cagr_pct, volatility_pct, buy_hold_volatility_pct, sharpe_ratio, buy_hold_sharpe_ratio,
        max_drawdown_pct, buy_hold_max_drawdown_pct, reviews_held, rebalances_executed, total_transaction_cost
    FROM {DB}.STRATEGY.STRATEGY_SCORECARD ORDER BY strategy_id""", [])


def _rebalance_summary(p):
    return (f"""SELECT strategy_id,
        COUNT(DISTINCT review_date) AS reviews_held,
        COUNT(DISTINCT IFF(is_executed, review_date, NULL)) AS rebalances_executed,
        ROUND(SUM(transaction_cost), 2) AS total_transaction_cost,
        ROUND(SUM(ABS(IFF(is_executed, trade_value, 0))), 2) AS total_abs_trade_value,
        ROUND(AVG(IFF(is_executed, max_abs_drift, NULL)) * 100, 2) AS avg_drift_pp_when_executed,
        MIN(IFF(is_executed, review_date, NULL)) AS first_rebalance, MAX(IFF(is_executed, review_date, NULL)) AS last_rebalance
    FROM {DB}.STRATEGY.FACT_REBALANCE_EVENT GROUP BY strategy_id ORDER BY strategy_id""", [])


def _rebalance_events(p):
    strategy = p.get("strategy_id")
    where, binds = ("WHERE is_executed AND strategy_id = ?", [strategy]) if strategy else ("WHERE is_executed", [])
    return (f"""SELECT strategy_id, review_date, sector_code, rebalance_action,
        ROUND(weight_before * 100, 2) AS weight_before_pct, ROUND(target_weight * 100, 2) AS target_weight_pct,
        ROUND(weight_difference * 100, 2) AS weight_difference_pp, ROUND(max_abs_drift * 100, 2) AS max_abs_drift_pp,
        ROUND(trade_value, 2) AS trade_value, ROUND(transaction_cost, 2) AS transaction_cost
    FROM {DB}.STRATEGY.FACT_REBALANCE_EVENT {where}
    ORDER BY review_date DESC, strategy_id, sector_code LIMIT {_limit(p, 40, 200)}""", binds)


def _allocation_drift(p):
    strategy = p.get("strategy_id")
    where, binds = ("WHERE h.strategy_id = ?", [strategy]) if strategy else ("", [])
    return (f"""SELECT h.strategy_id, h.trade_date, h.sector_code, ROUND(h.actual_weight * 100, 2) AS actual_weight_pct,
        ROUND(h.target_weight * 100, 2) AS target_weight_pct, ROUND(h.drift * 100, 2) AS drift_pp,
        ROUND(h.sleeve_value, 2) AS sleeve_value, d.drift_threshold * 100 AS drift_threshold_pp
    FROM {DB}.STRATEGY.FACT_PORTFOLIO_HOLDING_DAILY h
    JOIN {DB}.STRATEGY.DIM_SECTOR_STRATEGY d ON d.strategy_id = h.strategy_id
    {where}
    QUALIFY h.trade_date = MAX(h.trade_date) OVER (PARTITION BY h.strategy_id)
    ORDER BY h.strategy_id, h.sector_code""", binds)


def _portfolio_history(p):
    strategy = p.get("strategy_id")
    where, binds = ("WHERE strategy_id = ?", [strategy]) if strategy else ("", [])
    return (f"""SELECT strategy_id, trade_date, portfolio_value, buy_hold_value, transaction_cost, is_rebalance_day
    FROM {DB}.STRATEGY.FACT_PORTFOLIO_DAILY {where} ORDER BY strategy_id, trade_date""", binds)


def _latest_pipeline(p):
    return (f"""SELECT run_id, pipeline_name, run_status, start_time, end_time,
        DATEDIFF('second', start_time, end_time) AS duration_seconds, triggered_by, environment
    FROM {DB}.UTIL.PIPELINE_RUN ORDER BY start_time DESC LIMIT {_limit(p, 5, 50)}""", [])


def _latest_batch(p):
    return (f"""SELECT batch_id, batch_type, batch_status, start_time, end_time, file_count, rows_loaded, rows_inserted,
        rows_updated, rows_unchanged, rows_deleted, rows_rejected, rows_processed
    FROM {DB}.UTIL.BATCH_AUDIT WHERE COALESCE(rows_loaded, 0) + COALESCE(rows_processed, 0) > 0
    ORDER BY start_time DESC LIMIT {_limit(p, 1, 20)}""", [])


def _watermark(p):
    return (f"""SELECT pipeline_name, watermark_date, last_successful_batch_id, last_run_id, updated_at
    FROM {DB}.UTIL.LOAD_WATERMARK ORDER BY pipeline_name""", [])


def _data_availability(p):
    return (f"""SELECT MIN(trade_date) AS first_trade_date, MAX(trade_date) AS latest_trade_date,
        COUNT(DISTINCT trade_date) AS trading_days, COUNT(DISTINCT symbol) AS symbols,
        (SELECT COUNT(*) FROM {DB}.CLEAN.V_DIM_COMPANY_CURRENT) AS companies,
        (SELECT COUNT(*) FROM {DB}.CLEAN.DIM_SECTOR WHERE sector_code <> 'UNMAPPED') AS sectors
    FROM {DB}.CLEAN.VW_STOCK_NORMALIZED WHERE NOT COALESCE(is_deleted, FALSE)""", [])


TEMPLATES: dict[str, Template] = {
    t.name: t
    for t in [
        Template("sector_ranking", "Rank sectors by CAGR, volatility, Sharpe, drawdown or ending wealth (full history)",
                 ["ANALYTICS.SECTOR_SCORECARD"], _sector_ranking, {"type": "bar", "x": "SECTOR_NAME", "y": ["CAGR_PCT"]}),
        Template("company_ranking", "Rank companies by cumulative return, CAGR, volatility, Sharpe, drawdown, turnover",
                 ["ANALYTICS.COMPANY_PERFORMANCE"], _company_ranking, {"type": "bar", "x": "SYMBOL", "y": ["CUMULATIVE_RETURN_PCT"]}),
        Template("company_performance", "Full-history metrics for one company (needs symbol)",
                 ["ANALYTICS.COMPANY_PERFORMANCE"], _company_performance),
        Template("price_history", "Daily OHLC prices and volume for one company (needs symbol; optional dates)",
                 ["CLEAN.VW_STOCK_NORMALIZED"], _price_history, {"type": "line", "x": "TRADE_DATE", "y": ["CLOSE_PRICE"]}),
        Template("sector_annual", "Annual returns by year for given sectors (default IT and Healthcare)",
                 ["ANALYTICS.SECTOR_ANNUAL_PERFORMANCE"], _sector_annual,
                 {"type": "bar", "x": "TRADE_YEAR", "y": ["ANNUAL_RETURN_PCT"], "color": "SECTOR_NAME"}),
        Template("it_vs_healthcare_scorecard", "Full-history IT versus Healthcare scorecard",
                 ["ANALYTICS.V_IT_VS_HEALTHCARE_SCORECARD"], _it_vs_hc_scorecard),
        Template("sector_era", "Sector performance by market era (optional sector)",
                 ["ANALYTICS.SECTOR_ERA_PERFORMANCE"], _sector_era,
                 {"type": "bar", "x": "ERA_NAME", "y": ["CAGR_PCT"], "color": "SECTOR_NAME"}),
        Template("strategy_scorecard", "Compare strategies (CAGR, volatility, Sharpe, drawdown, costs) vs buy-and-hold",
                 ["STRATEGY.STRATEGY_SCORECARD"], _strategy_scorecard),
        Template("rebalance_summary", "Number of reviews/rebalances and total transaction cost per strategy",
                 ["STRATEGY.FACT_REBALANCE_EVENT"], _rebalance_summary),
        Template("rebalance_events", "Recent executed rebalance trades with drift and cost (optional strategy)",
                 ["STRATEGY.FACT_REBALANCE_EVENT"], _rebalance_events),
        Template("allocation_drift", "Latest actual vs target sector weight and drift (optional strategy)",
                 ["STRATEGY.FACT_PORTFOLIO_HOLDING_DAILY", "STRATEGY.DIM_SECTOR_STRATEGY"], _allocation_drift,
                 {"type": "bar", "x": "SECTOR_CODE", "y": ["ACTUAL_WEIGHT_PCT", "TARGET_WEIGHT_PCT"]}),
        Template("portfolio_history", "Daily rebalanced vs buy-and-hold portfolio value (optional strategy)",
                 ["STRATEGY.FACT_PORTFOLIO_DAILY"], _portfolio_history,
                 {"type": "line", "x": "TRADE_DATE", "y": ["PORTFOLIO_VALUE", "BUY_HOLD_VALUE"], "color": "STRATEGY_ID"}),
        Template("latest_pipeline", "Latest pipeline runs and status", ["UTIL.PIPELINE_RUN"], _latest_pipeline),
        Template("latest_batch", "Row counts (inserted/updated/unchanged/rejected) of the latest batch that processed data",
                 ["UTIL.BATCH_AUDIT"], _latest_batch),
        Template("watermark", "Latest load watermark date per pipeline", ["UTIL.LOAD_WATERMARK"], _watermark),
        Template("data_availability", "Date range, trading days, number of companies, symbols and sectors",
                 ["CLEAN.VW_STOCK_NORMALIZED", "CLEAN.V_DIM_COMPANY_CURRENT", "CLEAN.DIM_SECTOR"], _data_availability),
    ]
}
REQUIRES_SYMBOL = {"company_performance", "price_history"}


def run_template(name: str, params: dict | None = None) -> SQLResult:
    if name not in TEMPLATES:
        raise KeyError(f"Unknown template {name}")
    params = params or {}
    if name in REQUIRES_SYMBOL and not params.get("symbol"):
        raise ValueError("A company symbol is required for this question")
    tpl = TEMPLATES[name]
    sql, binds = tpl.builder(params)
    cap = load_config()["sql"]["max_template_rows"]
    if not re.search(r"\bLIMIT\s+\d+\s*$", sql, re.IGNORECASE):
        sql = f"{sql}\nLIMIT {int(cap)}"  # inside the statement so ORDER BY is honoured
    df = run_query(sql, binds)
    chart = dict(tpl.chart) if tpl.chart else None
    if name == "portfolio_history" and params.get("strategy_id") and chart:
        chart.pop("color", None)
    return SQLResult(f"TEMPLATE:{name}", sql, df, [f"{DB}.{t}" for t in tpl.tables], tpl.description, binds, chart=chart)


# ----------------------------------------------------------------------------
# Cortex Analyst (REST API: /api/v2/cortex/analyst/message)
# ----------------------------------------------------------------------------
ANALYST_PATH = "/api/v2/cortex/analyst/message"


class AnalystUnavailable(RuntimeError):
    pass


def _post_analyst(body: dict) -> dict:
    timeout_ms = load_config()["analyst"]["timeout_ms"]
    if is_streamlit_in_snowflake():
        import _snowflake

        resp = _snowflake.send_snow_api_request("POST", ANALYST_PATH, {}, {}, body, None, timeout_ms)
        status = resp.get("status", 500)
        content = json.loads(resp["content"]) if resp.get("content") else {}
    else:  # local development: reuse the connector's session token
        import requests

        conn = get_session().connection
        r = requests.post(
            f"https://{conn.host}{ANALYST_PATH}",
            json=body,
            headers={"Authorization": f'Snowflake Token="{conn.rest.token}"', "Content-Type": "application/json"},
            timeout=timeout_ms / 1000,
        )
        status, content = r.status_code, (r.json() if r.content else {})
    if status >= 400:
        raise AnalystUnavailable(f"Cortex Analyst HTTP {status}: {str(content.get('message', ''))[:200]}")
    return content


def ask_analyst(question: str) -> tuple[str | None, str | None, list[str]]:
    """Return (sql, explanation_text, suggestions)."""
    cfg = load_config()["analyst"]
    if not cfg.get("enabled", True):
        raise AnalystUnavailable("Cortex Analyst disabled in configuration")
    body = {
        "messages": [{"role": "user", "content": [{"type": "text", "text": question}]}],
        "semantic_view": cfg["semantic_view"],
    }
    content = _post_analyst(body)
    sql, texts, suggestions = None, [], []
    for item in content.get("message", {}).get("content", []):
        if item.get("type") == "sql":
            sql = item.get("statement")
        elif item.get("type") == "text":
            texts.append(item.get("text", ""))
        elif item.get("type") == "suggestions":
            suggestions.extend(item.get("suggestions", []))
    return sql, "\n".join(texts) or None, suggestions


def run_analyst(question: str) -> SQLResult | None:
    sql, text, suggestions = ask_analyst(question)
    if not sql:
        return SQLResult("CORTEX_ANALYST", "", pd.DataFrame(), [], "Cortex Analyst returned no SQL",
                         analyst_text=(text or "") + ("\nSuggestions: " + "; ".join(suggestions) if suggestions else ""))
    safe_sql = validate_select_sql(sql)  # raises UnsafeSQLError
    cap = load_config()["sql"]["max_result_rows"]
    df = run_query_capped(safe_sql, cap)
    tables = sorted(_explain_objects(safe_sql))
    return SQLResult("CORTEX_ANALYST", safe_sql, df, tables, "SQL generated by Cortex Analyst and validated",
                     analyst_text=text, chart=infer_chart(df))


def infer_chart(df: pd.DataFrame) -> dict | None:
    if df is None or df.empty or len(df.columns) < 2:
        return None
    cols = list(df.columns)
    date_cols = [c for c in cols if pd.api.types.is_datetime64_any_dtype(df[c]) or "DATE" in c.upper() or c.upper() in ("MONTH", "TRADE_MONTH")]
    num_cols = [c for c in cols if pd.api.types.is_numeric_dtype(df[c]) and c not in date_cols
                and not c.upper().endswith(("_ID", "_RANK", "YEAR"))]
    cat_cols = [c for c in cols if c not in num_cols and c not in date_cols]
    if not num_cols:
        return None
    if date_cols and len(df) > 2:
        return {"type": "line", "x": date_cols[0], "y": num_cols[:2], "color": cat_cols[0] if cat_cols and df[cat_cols[0]].nunique() <= 12 else None}
    year_cols = [c for c in cols if c.upper().endswith("YEAR")]
    x = year_cols[0] if year_cols else (cat_cols[0] if cat_cols else None)
    if x and 1 < len(df) <= 60:
        color = cat_cols[0] if year_cols and cat_cols else None
        return {"type": "bar", "x": x, "y": num_cols[:1], "color": color}
    return None


def describe_templates() -> str:
    return "\n".join(f"- {t.name}: {t.description}" for t in TEMPLATES.values())


__all__ = ["SQLResult", "TEMPLATES", "run_template", "run_analyst", "AnalystUnavailable", "UnsafeSQLError",
           "describe_templates", "infer_chart"]
