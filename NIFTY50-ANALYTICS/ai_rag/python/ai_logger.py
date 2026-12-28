"""Non-sensitive query and feedback logging into NIFTY50_DB.AI.

Logged: ids, truncated question, intent, route, model, cited chunk ids, row
counts, latency, status and exception class. Never logged: answers, SQL
result rows, credentials or full error messages. Logging failures never
break the user experience.
"""

from __future__ import annotations

import json
import uuid

from snowflake_session import get_session, load_config


def _question(text: str) -> str | None:
    cfg = load_config()["logging"]
    return (text or "")[:500] if cfg.get("store_question_text", True) else None


def log_query(resp, question: str, session_id: str, user_name: str | None, page: str) -> None:
    if not load_config()["logging"].get("enabled", True):
        return
    try:
        sql_result = getattr(resp, "sql_result", None)
        source_ids = [c.chunk_id for c in (resp.chunks or [])]
        get_session().sql(
            """INSERT INTO NIFTY50_DB.AI.AI_QUERY_LOG
               (log_id, session_id, user_name, page, question_text, intent, route, model, search_results,
                source_ids, sql_source, sql_rows, latency_ms, status, error_class)
               SELECT ?, ?, ?, ?, ?, ?, ?, ?, ?, PARSE_JSON(?), ?, ?, ?, ?, ?""",
            params=[
                resp.log_id, session_id, user_name, page, _question(question), resp.intent, resp.route, resp.model,
                len(source_ids), json.dumps(source_ids),
                sql_result.source if sql_result is not None else "NONE",
                len(sql_result.data) if sql_result is not None else None,
                resp.latency_ms, resp.status,
                getattr(resp, "error_class", None),
            ],
        ).collect()
    except Exception:
        pass


def log_feedback(log_id: str, session_id: str, user_name: str | None, rating: int, comment: str | None = None) -> bool:
    try:
        get_session().sql(
            """INSERT INTO NIFTY50_DB.AI.AI_RESPONSE_FEEDBACK
               (feedback_id, log_id, session_id, user_name, rating, feedback_text)
               SELECT ?, ?, ?, ?, ?, ?""",
            params=[str(uuid.uuid4()), log_id, session_id, user_name, 1 if rating > 0 else -1, (comment or "")[:500] or None],
        ).collect()
        return True
    except Exception:
        return False
