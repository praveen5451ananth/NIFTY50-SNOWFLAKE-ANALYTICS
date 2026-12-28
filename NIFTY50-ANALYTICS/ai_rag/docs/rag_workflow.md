# RAG Workflow — explained simply

## What is RAG?
A large language model (LLM) writes fluent text, but it does not *know* your Snowflake data and may invent numbers ("hallucinate"). **Retrieval-Augmented Generation** fixes that: before the model writes anything, the app **retrieves evidence** from Snowflake and the model is told to answer **only from that evidence**.

## Key concepts

| Concept | Plain explanation | In this project |
|---|---|---|
| Token | A word piece (≈ ¾ of a word). Models read and are billed in tokens. | Answers capped at 1200 tokens; history trimmed. |
| Chunking | Splitting long text into overlapping passages so each one is about one topic and fits the model's context. | Docs >2000 chars split into ~1500-char chunks with 200 overlap via `SPLIT_TEXT_RECURSIVE_CHARACTER` (breaks at headings → paragraphs → sentences). Short summaries stay whole. |
| Embedding | A list of numbers representing meaning. Similar meaning → similar vectors. | Cortex Search computes them automatically with `snowflake-arctic-embed-l-v2.0`. |
| Vector similarity | A score (cosine) of how close two embeddings are. | Finds "technology stocks risk" even if the doc says "IT volatility". |
| Hybrid search | Vector similarity + keyword match + re-ranker. | Built into Cortex Search; scores visible to admins in the Knowledge Explorer. |
| Grounding | Forcing answers to come from evidence, with citations. | `[1]`, `[SQL]` citations; "available data does not support an answer". |
| Semantic view | Business description of tables, joins and metrics for text-to-SQL. | `AI.NIFTY50_SEMANTIC_VIEW` used by Cortex Analyst. |

## Step by step

1. **Build knowledge (batch).** `V_KB_SOURCE` converts rows into sentences, e.g. *"Historical performance of Infosys Ltd. (INFY), sector IT, from 2000-01-03 to 2021-04-30 … CAGR: 1.96% …"*. Curated concept docs and uploaded Markdown/PDF files are added.
2. **Detect change.** Each document gets `CONTENT_HASH = SHA2(title|content|metadata)`. The sync MERGE updates only documents whose hash changed.
3. **Chunk changed documents only.** Old chunks of changed documents are deleted, new ones inserted (`CHUNK_ID = DOCUMENT_ID#index`, so duplicates are impossible).
4. **Index.** Cortex Search sees the changes (change tracking) and re-embeds only those rows within its target lag (or immediately when the refresh procedure calls `ALTER CORTEX SEARCH SERVICE … REFRESH`).
5. **Ask.** The router classifies the question (DOCUMENT / ANALYTICAL / HYBRID / OUT_OF_SCOPE) and extracts company, sector, strategy and dates.
6. **Retrieve.** Documents through Cortex Search (with metadata filters); numbers through a parameterized template or Cortex Analyst SQL that passed validation.
7. **Generate.** `AI_COMPLETE` receives the rules + delimited evidence + short history and writes the answer with citations.
8. **Show & log.** The app renders the answer, an automatic chart, SQL, sources and feedback buttons; metadata goes to `AI_QUERY_LOG`.

## Why numbers never come from vector search
Vector search finds *similar text*; it cannot sum, rank or filter dates exactly. All counts, rankings, returns and prices are computed by **Snowflake SQL** at question time. Knowledge documents contain rounded numbers only to help retrieval and explanation.

## Incremental refresh and historical corrections

```mermaid
flowchart TD
    P[Existing daily pipeline 19:00 IST] -->|writes BATCH_AUDIT row| S[AI_BATCH_AUDIT_STREAM<br/>own offset]
    S -->|SYSTEM$STREAM_HAS_DATA| T[AI_KNOWLEDGE_REFRESH_TASK 19:45 IST]
    T --> R[SP_REFRESH_AI_LAYER]
    R --> A[Parse new/changed staged files]
    R --> B[Regenerate documents → hash MERGE]
    B --> C[Re-chunk changed documents]
    C --> D[Cortex Search refresh]
    R --> E[Consume AI stream + AI_REFRESH_AUDIT]
```

A corrected price for **2015** (older than the watermark) changes ANALYTICS/STRATEGY outputs → the generated document text changes → new hash → that document is re-chunked. Date-based "greater than watermark" logic would miss it; hash-based logic does not. Production streams are never read by the AI layer.
