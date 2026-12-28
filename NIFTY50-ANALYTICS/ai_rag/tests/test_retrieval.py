"""Retrieval tests: Cortex Search returns the right evidence, filters work, chunks are consistent."""

import pytest

import knowledge_retriever as kr
from conftest import scalar

EXPECTED_TOP3 = [
    ("Explain the difference between stream offsets, watermarks and file manifests", "CONCEPT:STREAM_WATERMARK_MANIFEST"),
    ("How is the Sharpe ratio calculated in this project?", "CONCEPT:METRICS"),
    ("Why did the IT_HC_5050 portfolio require rebalancing?", "REBALANCING:IT_HC_5050"),
    ("Infosys company profile", "COMPANY_PROFILE:INFY"),
    ("Is the benchmark the official NIFTY 50 index?", "CONCEPT:BENCHMARK"),
    ("Explain how data moves from RAW to CLEAN to ANALYTICS", "CONCEPT:MEDALLION_FLOW"),
]


@pytest.mark.parametrize("question,document_id", EXPECTED_TOP3)
def test_expected_document_in_top3(session, question, document_id):
    ids = [c.document_id for c in kr.search(question, limit=3)]
    assert document_id in ids, f"{document_id} not in {ids}"


def test_sector_filter_only_returns_that_sector(session):
    chunks = kr.search("volatility and drawdown", {"SECTOR_CODE": "IT"}, limit=8)
    assert chunks and all(c.metadata["SECTOR_CODE"] == "IT" for c in chunks)


def test_company_and_type_filter(session):
    chunks = kr.search("performance", {"COMPANY_SYMBOL": "INFY", "DOCUMENT_TYPE": "COMPANY_PERFORMANCE"}, limit=5)
    assert len(chunks) == 1 and chunks[0].document_id == "COMPANY_PERFORMANCE:INFY"


def test_multi_value_document_type_filter(session):
    chunks = kr.search("strategy", {"DOCUMENT_TYPE": ["STRATEGY", "REBALANCING"]}, limit=10)
    assert chunks and {c.document_type for c in chunks} <= {"STRATEGY", "REBALANCING"}


def test_result_count_is_capped(session):
    cap = kr.load_config()["search"]["max_results"]
    assert len(kr.search("NIFTY 50", limit=500)) <= cap


def test_filter_builder():
    assert kr.build_filter(None) is None
    assert kr.build_filter({"SECTOR_CODE": "IT"}) == {"@eq": {"SECTOR_CODE": "IT"}}
    assert kr.build_filter({"NOT_AN_ATTRIBUTE": "x"}) is None
    f = kr.build_filter({"SECTOR_CODE": "IT", "DOCUMENT_TYPE": ["A", "B"]})
    assert "@and" in f and len(f["@and"]) == 2


def test_no_duplicate_or_stale_chunks(session):
    assert scalar(session, "SELECT COUNT(*) FROM (SELECT chunk_id FROM NIFTY50_DB.AI.AI_DOCUMENT_CHUNKS GROUP BY 1 HAVING COUNT(*) > 1)") == 0
    assert scalar(session, """SELECT COUNT(*) FROM NIFTY50_DB.AI.AI_DOCUMENT_CHUNKS c WHERE NOT EXISTS (
        SELECT 1 FROM NIFTY50_DB.AI.AI_KNOWLEDGE_BASE k
        WHERE k.document_id = c.document_id AND k.is_active AND k.content_hash = c.content_hash)""") == 0


def test_every_active_document_is_chunked(session):
    assert scalar(session, """SELECT COUNT(*) FROM NIFTY50_DB.AI.AI_KNOWLEDGE_BASE k
        WHERE k.is_active AND NOT EXISTS (SELECT 1 FROM NIFTY50_DB.AI.AI_DOCUMENT_CHUNKS c WHERE c.document_id = k.document_id)""") == 0


def test_every_current_company_has_profile(session):
    assert scalar(session, """SELECT COUNT(*) FROM NIFTY50_DB.CLEAN.V_DIM_COMPANY_CURRENT c WHERE NOT EXISTS (
        SELECT 1 FROM NIFTY50_DB.AI.AI_KNOWLEDGE_BASE k WHERE k.document_id = 'COMPANY_PROFILE:' || c.symbol AND k.is_active)""") == 0
