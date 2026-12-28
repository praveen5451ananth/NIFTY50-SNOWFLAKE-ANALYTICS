"""Shared pytest setup: make ai_rag/python importable and provide a Snowflake session.

Run from the repository root:
    pip install -r ai_rag/tests/requirements-test.txt
    pytest ai_rag/tests -v
Uses the Snowflake CLI connection named in ai_config.yaml (or SNOWFLAKE_CONNECTION_NAME).
Set NIFTY50_TEST_ROLE=NIFTY50_AI_APP to run everything with the app's least-privilege role.
"""

import os
import sys
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "python"))
os.environ.setdefault("NIFTY50_AI_CONFIG", str(ROOT / "config" / "ai_config.yaml"))


@pytest.fixture(scope="session")
def session():
    import snowflake_session

    s = snowflake_session.get_session()
    role = os.environ.get("NIFTY50_TEST_ROLE")
    if role:
        s.use_role(role)
        s.sql("USE SECONDARY ROLES NONE").collect()
        s.use_warehouse(snowflake_session.load_config()["snowflake"]["warehouse"])
    return s


def scalar(session, sql, params=None):
    return session.sql(sql, params=params or []).collect()[0][0]
