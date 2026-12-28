"""Snowflake session and configuration helpers.

Inside Streamlit in Snowflake the active session is reused (no credentials in
code). Outside Snowflake (local tests) a Snowflake CLI connection from
~/.snowflake/connections.toml is used.
"""

from __future__ import annotations

import os
from functools import lru_cache
from pathlib import Path
from typing import Any

import yaml

_HERE = Path(__file__).resolve().parent
_CONFIG_CANDIDATES = [
    _HERE / "ai_config.yaml",  # flat Streamlit in Snowflake deployment
    _HERE.parent / "config" / "ai_config.yaml",  # repository layout
]


@lru_cache(maxsize=1)
def load_config() -> dict[str, Any]:
    override = os.environ.get("NIFTY50_AI_CONFIG")
    paths = [Path(override)] if override else _CONFIG_CANDIDATES
    for path in paths:
        if path.exists():
            with open(path, encoding="utf-8") as fh:
                return yaml.safe_load(fh)
    raise FileNotFoundError("ai_config.yaml not found in " + ", ".join(str(p) for p in paths))


_SESSION = None


def get_session():
    """Return the active Snowpark session, creating a local one if needed."""
    global _SESSION
    if _SESSION is not None:
        return _SESSION
    try:
        from snowflake.snowpark.context import get_active_session

        _SESSION = get_active_session()
    except Exception:
        from snowflake.snowpark import Session

        cfg = load_config()["snowflake"]
        _SESSION = Session.builder.configs(
            {"connection_name": os.environ.get("SNOWFLAKE_CONNECTION_NAME", cfg["connection_name"])}
        ).create()
        _SESSION.use_warehouse(cfg["warehouse"])
    return _SESSION


def is_streamlit_in_snowflake() -> bool:
    try:
        import _snowflake  # noqa: F401  (only importable inside Snowflake)

        return True
    except ImportError:
        return False


def run_query(sql: str, params: list | None = None, timeout_seconds: int | None = None):
    """Run a read query with bind parameters and a statement timeout; return pandas."""
    cfg = load_config()["sql"]
    timeout = timeout_seconds or cfg["statement_timeout_seconds"]
    return (
        get_session()
        .sql(sql, params=params or [])
        .to_pandas(statement_params={"STATEMENT_TIMEOUT_IN_SECONDS": str(timeout)})
    )


def run_query_capped(sql: str, max_rows: int, timeout_seconds: int | None = None):
    """Run SQL without binds and fetch at most max_rows rows, preserving the query's ORDER BY.

    Used for validated Cortex Analyst SQL: wrapping it in an outer LIMIT would not
    guarantee the inner ORDER BY, so the row cap is applied while streaming results.
    """
    import pandas as pd

    timeout = timeout_seconds or load_config()["sql"]["statement_timeout_seconds"]
    frame = get_session().sql(sql)
    columns = [f.name.strip('"') for f in frame.schema.fields]
    rows = []
    for row in frame.to_local_iterator(statement_params={"STATEMENT_TIMEOUT_IN_SECONDS": str(timeout)}):
        if len(rows) >= max_rows:
            break
        rows.append(tuple(row))
    return pd.DataFrame.from_records(rows, columns=columns)
