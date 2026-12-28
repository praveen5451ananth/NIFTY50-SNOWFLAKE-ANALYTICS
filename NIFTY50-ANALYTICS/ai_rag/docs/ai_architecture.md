# NIFTY50 AI — Architecture

## 1. Big picture

```mermaid
flowchart LR
    subgraph EXISTING["Existing NIFTY50 pipeline (unchanged)"]
        RAW[RAW] --> CLEAN[CLEAN] --> ANALYTICS[ANALYTICS]
        CLEAN --> STRATEGY[STRATEGY]
        UTIL[(UTIL audit / CDC / watermark)]
    end

    subgraph AI["NIFTY50_DB.AI (new, independent)"]
        CUR[AI_CURATED_DOCUMENTS] --> V[V_KB_SOURCE]
        STG[@AI_DOCS_STAGE<br/>.md / .pdf] --> SD[AI_STAGED_DOCUMENTS]
        SD --> V
        V -->|SP_SYNC_KNOWLEDGE_BASE<br/>hash MERGE| KB[AI_KNOWLEDGE_BASE]
        KB -->|SP_BUILD_DOCUMENT_CHUNKS<br/>changed docs only| CH[AI_DOCUMENT_CHUNKS]
        CH --> CSS[[NIFTY50_CORTEX_SEARCH]]
        SV[[NIFTY50_SEMANTIC_VIEW]]
        STRM[AI_BATCH_AUDIT_STREAM] --> TASK[AI_KNOWLEDGE_REFRESH_TASK<br/>19:45 IST]
        TASK --> REF[SP_REFRESH_AI_LAYER]
        LOG[AI_QUERY_LOG / AI_RESPONSE_FEEDBACK / AI_REFRESH_AUDIT]
    end

    CLEAN & ANALYTICS & STRATEGY & UTIL --> V
    UTIL -.dedicated stream.-> STRM
    CLEAN & ANALYTICS & STRATEGY --> SV

    subgraph APP["Streamlit in Snowflake: NIFTY50_AI_APP (owner role NIFTY50_AI_APP)"]
        UI[5 pages] --> GR[guardrails] --> RT[query_router]
        RT --> KR[knowledge_retriever] --> CSS
        RT --> AS[analyst_service] --> SV
        AS --> TPL[SQL templates]
        RT --> LLM[llm_service<br/>AI_COMPLETE]
        RT --> LG[ai_logger] --> LOG
    end
```

## 2. Request flow (hybrid RAG)

```mermaid
sequenceDiagram
    participant U as User
    participant G as Guardrails
    participant R as Router (AI_COMPLETE JSON)
    participant S as Cortex Search
    participant T as Templates / Cortex Analyst
    participant V as SQL validator
    participant L as AI_COMPLETE
    U->>G: question
    G-->>U: blocked (injection / write / secrets)
    G->>R: clean question + last 6 turns
    R->>R: intent, template, symbol, sector, strategy, dates, standalone question
    alt DOCUMENT or HYBRID
        R->>S: SEARCH_PREVIEW(query, filters, limit<=10)
    end
    alt ANALYTICAL or HYBRID
        R->>T: template with bind params, else Analyst
        T->>V: Analyst SQL -> single SELECT? allow-listed objects (EXPLAIN)?
        V->>T: execute with timeout + row cap
    end
    S-->>L: delimited chunks [1..n]
    T-->>L: [SQL] rows + tables
    L-->>U: grounded answer, citations, chart, SQL, feedback
```

## 3. Components

| Layer | Object / module | Responsibility |
|---|---|---|
| Knowledge | `AI.V_KB_SOURCE` | Turns verified rows into natural-language documents (12+ categories) |
| Knowledge | `AI.SP_SYNC_KNOWLEDGE_BASE` | Idempotent MERGE by `CONTENT_HASH`; deactivates vanished sources |
| Chunking | `AI.SP_BUILD_DOCUMENT_CHUNKS` | Re-chunks only changed documents; ≤2000 chars = 1 chunk; else 1500/200 recursive split |
| Docs | `AI.SP_LOAD_STAGED_DOCUMENTS` | Parses new/changed `.md/.txt` (text) and `.pdf/.docx/.pptx` (`AI_PARSE_DOCUMENT`) by MD5 |
| Retrieval | `AI.NIFTY50_CORTEX_SEARCH` | Hybrid vector + keyword search, arctic-embed-l-v2.0, 1-day target lag, attribute filters |
| Analytics | `AI.NIFTY50_SEMANTIC_VIEW` | 20 logical tables with true-grain primary keys, many-to-one relationships, non-summing metrics, 10 verified queries |
| Refresh | `AI.SP_REFRESH_AI_LAYER`, `AI.AI_KNOWLEDGE_REFRESH_TASK`, `AI.AI_BATCH_AUDIT_STREAM` | Incremental, idempotent refresh after the daily pipeline |
| App | `snowflake_session.py` | Active session reuse, config, query helpers with timeouts |
| App | `guardrails.py` | Input screening, untrusted-content delimiting, read-only SQL validation |
| App | `knowledge_retriever.py` | Cortex Search calls, filter builder, capped result count |
| App | `analyst_service.py` | 16 parameterized templates + Cortex Analyst REST client |
| App | `query_router.py` | Intent classification + orchestration |
| App | `llm_service.py` | System prompt, prompt assembly, model fallback |
| App | `ai_logger.py` | Non-sensitive metadata logging and feedback |

## 4. Object reference (purpose, grain, key columns)

| Object | Grain | Key columns |
|---|---|---|
| `AI_KNOWLEDGE_BASE` | one knowledge document | DOCUMENT_ID (PK), DOCUMENT_TYPE, TITLE, CONTENT, SOURCE_SCHEMA/TABLE/KEY, SECTOR_CODE, COMPANY_SYMBOL, STRATEGY_ID, AS_OF_DATE, CONTENT_HASH, IS_ACTIVE |
| `AI_DOCUMENT_CHUNKS` | one chunk of an active document | CHUNK_ID = DOCUMENT_ID#n (PK), CHUNK_TEXT, SEARCH_TEXT (indexed), metadata copied from the document, CONTENT_HASH |
| `AI_CURATED_DOCUMENTS` | one concept document | architecture, CDC, watermark, methodology, glossary text |
| `AI_STAGED_DOCUMENTS` | one uploaded file | RELATIVE_PATH (PK), FILE_MD5, CONTENT, PARSE_STATUS |
| `AI_QUERY_LOG` | one assistant answer | LOG_ID, SESSION_ID, USER_NAME, QUESTION_TEXT (≤500 chars), INTENT, ROUTE, MODEL, SOURCE_IDS, SQL_SOURCE, SQL_ROWS, LATENCY_MS, STATUS, ERROR_CLASS |
| `AI_RESPONSE_FEEDBACK` | one thumbs click | FEEDBACK_ID, LOG_ID, RATING (1/-1) |
| `AI_REFRESH_AUDIT` | one refresh run | counts of docs inserted/updated/deactivated and chunks deleted/inserted |
| `V_CDC_CHANGE_SUMMARY` | batch × table × change type | counts only (no record details) |
| `V_DQ_REJECTION_SUMMARY` | batch × source × reason | counts only (no payloads) |
| `AI_CHAT_HISTORY` | *not created* | chat history lives only in Streamlit session state |

## 5. Security model

| Control | Implementation |
|---|---|
| Least privilege | App is **owned by `NIFTY50_AI_APP`** (owner's rights): SELECT on CLEAN/ANALYTICS/STRATEGY + 6 UTIL monitoring tables, SELECT on AI knowledge, INSERT-only on log tables, USAGE on search service, SELECT on semantic view. No RAW, no CDC payloads, no rejected-row payloads. |
| Separate write privileges | `NIFTY50_AI_ADMIN` alone writes AI tables and runs the refresh. |
| Viewers | Receive USAGE on the Streamlit only (DATA_ANALYST, BI_DEVELOPER). |
| SQL safety | Templates use bind parameters + whitelisted ORDER BY; Analyst SQL must parse as one SELECT, contain no DDL/DML keywords, and resolve (via `EXPLAIN`) only to allow-listed base tables; 60 s timeout; ≤1000 rows. |
| Prompt injection | Pattern screening before any LLM call; evidence and history wrapped in `<retrieved_documents>`, `<sql_result>`, `<conversation_history>` tags and declared untrusted in the system prompt. |
| Pipeline errors | `ERROR_MESSAGE` shown only to `app.admin_users`, truncated to 200 chars. |
| Cost | Search results capped at 10, history 6 turns × 600 chars, answers ≤1200 tokens, refresh task gated by `SYSTEM$STREAM_HAS_DATA`, Search target lag 1 day. |
| Secrets | None in code: active session in SiS, Snowflake CLI connection locally. |
| Model availability | Ordered model list (`claude-sonnet-4-5` → `llama3.1-70b`); router falls back to keyword heuristics; app shows retrieved evidence if no model answers. |
