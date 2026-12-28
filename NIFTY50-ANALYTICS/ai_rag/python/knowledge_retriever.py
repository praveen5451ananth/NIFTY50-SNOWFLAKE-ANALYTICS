"""Cortex Search retrieval over NIFTY50_DB.AI.NIFTY50_CORTEX_SEARCH."""

from __future__ import annotations

import json
from dataclasses import dataclass

from snowflake_session import get_session, load_config

RETURN_COLUMNS = [
    "CHUNK_ID", "DOCUMENT_ID", "TITLE", "DOCUMENT_TYPE", "CHUNK_TEXT", "CHUNK_INDEX", "CHUNK_COUNT",
    "SOURCE_SCHEMA", "SOURCE_TABLE", "SOURCE_KEY", "SECTOR_CODE", "COMPANY_SYMBOL", "STRATEGY_ID", "AS_OF_DATE",
]
FILTER_ATTRIBUTES = ("DOCUMENT_TYPE", "SECTOR_CODE", "COMPANY_SYMBOL", "STRATEGY_ID", "SOURCE_TABLE")


@dataclass
class RetrievedChunk:
    chunk_id: str
    document_id: str
    title: str
    document_type: str
    text: str
    source: str
    as_of_date: str | None
    cosine_similarity: float | None
    reranker_score: float | None
    text_match: float | None
    metadata: dict


def build_filter(filters: dict | None) -> dict | None:
    """Translate {"SECTOR_CODE": "IT", "DOCUMENT_TYPE": ["A", "B"]} into Cortex Search filter syntax."""
    if not filters:
        return None
    clauses = []
    for key, value in filters.items():
        key = key.upper()
        if key not in FILTER_ATTRIBUTES or value in (None, "", []):
            continue
        values = value if isinstance(value, (list, tuple)) else [value]
        ors = [{"@eq": {key: str(v)}} for v in values]
        clauses.append(ors[0] if len(ors) == 1 else {"@or": ors})
    if not clauses:
        return None
    return clauses[0] if len(clauses) == 1 else {"@and": clauses}


def search(query: str, filters: dict | None = None, limit: int | None = None) -> list[RetrievedChunk]:
    cfg = load_config()["search"]
    limit = max(1, min(int(limit or cfg["default_results"]), cfg["max_results"]))
    body = {"query": query[:1000], "columns": RETURN_COLUMNS, "limit": limit}
    flt = build_filter(filters)
    if flt:
        body["filter"] = flt
    raw = (
        get_session()
        .sql("SELECT SNOWFLAKE.CORTEX.SEARCH_PREVIEW(?, ?) AS r", params=[cfg["service"], json.dumps(body)])
        .collect()[0]["R"]
    )
    results = json.loads(raw).get("results", [])
    chunks = []
    for r in results:
        scores = r.get("@scores", {}) or {}
        chunks.append(
            RetrievedChunk(
                chunk_id=r.get("CHUNK_ID"),
                document_id=r.get("DOCUMENT_ID"),
                title=r.get("TITLE"),
                document_type=r.get("DOCUMENT_TYPE"),
                text=(r.get("CHUNK_TEXT") or "")[: cfg["max_chunk_chars"]],
                source=".".join(p for p in (r.get("SOURCE_SCHEMA"), r.get("SOURCE_TABLE")) if p),
                as_of_date=r.get("AS_OF_DATE"),
                cosine_similarity=scores.get("cosine_similarity"),
                reranker_score=scores.get("reranker_score"),
                text_match=scores.get("text_match"),
                metadata={k: r.get(k) for k in ("SOURCE_KEY", "SECTOR_CODE", "COMPANY_SYMBOL", "STRATEGY_ID",
                                                "CHUNK_INDEX", "CHUNK_COUNT")},
            )
        )
    return chunks


def search_with_fallback(query: str, filters: dict | None, limit: int | None = None) -> list[RetrievedChunk]:
    """Filtered search first; if filters are too narrow, retry unfiltered."""
    chunks = search(query, filters, limit)
    if not chunks and filters:
        chunks = search(query, None, limit)
    return chunks
