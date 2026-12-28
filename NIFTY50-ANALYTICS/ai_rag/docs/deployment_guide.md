# Deployment Guide

All steps run inside Snowflake. No external LLM keys, vector databases or cloud storage are used.

## Prerequisites (validated by `sql/00_ai_prerequisite_checks.sql`)
- ACCOUNTADMIN (or a role able to create roles, schemas and grants) for the one-time setup.
- `SNOWFLAKE.CORTEX_USER` database role (granted to PUBLIC by default).
- Cross-region inference enabled if a model is not hosted in your region (`CORTEX_ENABLED_CROSS_REGION`); this account: `ANY_REGION`.
- Models used: `claude-sonnet-4-5` (primary) and `llama3.1-70b` (fallback); embeddings `snowflake-arctic-embed-l-v2.0`. Change them in `config/ai_config.yaml` if needed.
- Warehouse `NIFTY50_WH` (X-Small is sufficient).

## Where to run
- **SQL scripts**: Snowsight → *Projects → Workspaces* → open the `.sql` file → select role/warehouse → *Run all*. Or Snowflake CLI: `snow sql -f <file>`.
- **File uploads**: Snowflake CLI `snow stage copy …` or Snowsight → *Data → Databases → NIFTY50_DB → AI → Stages → + Files*.

## Order of execution

| # | File | Creates | Expected result |
|---|---|---|---|
| 0 | `00_ai_prerequisite_checks.sql` | nothing (read-only) | models answer `OK`; object list; data range 2000-01-03 → latest |
| 1 | `01_create_ai_schema.sql` | roles `NIFTY50_AI_ADMIN`, `NIFTY50_AI_APP`, schema `AI`, stage `AI_DOCS_STAGE`, read grants | "Role … created", "Schema AI successfully created" |
| 2 | `02_create_ai_tables.sql` | 7 tables + 2 summary views | `SHOW TABLES` lists 7 AI tables |
| — | upload docs | `snow stage copy "docs/*.md" @NIFTY50_DB.AI.AI_DOCS_STAGE/project_docs/ --overwrite` (+ README.md) | files `UPLOADED` |
| 3 | `03_build_knowledge_base.sql` | curated docs, `V_KB_SOURCE`, `SP_SYNC_KNOWLEDGE_BASE` | ~150 documents in 15+ categories |
| 4 | `04_create_document_chunks.sql` | `SP_LOAD_STAGED_DOCUMENTS`, `SP_BUILD_DOCUMENT_CHUNKS` | ~250 chunks; duplicate/stale checks return 0 rows |
| 5 | `05_create_cortex_search.sql` | `NIFTY50_CORTEX_SEARCH` | 3 test searches return relevant titles |
| 6 | `06_create_semantic_view.sql` | `NIFTY50_SEMANTIC_VIEW` | sector CAGR list; rebalances 30 / 25 matching the scorecard |
| 7 | `07_create_ai_refresh_procedure.sql` | `AI_BATCH_AUDIT_STREAM`, `SP_REFRESH_AI_LAYER` | second run reports 0 changes (idempotent) |
| 8 | `08_create_ai_refresh_task.sql` | `AI_KNOWLEDGE_REFRESH_TASK` (19:45 IST) | task state `started` |
| 9 | `09_validate_ai_pipeline.sql` | validation only | every row `PASS` |
| 10 | `10_deploy_streamlit.sql` + uploads | `STREAMLIT_STAGE`, Streamlit `NIFTY50_AI_APP` | app listed, owner `NIFTY50_AI_APP` |

## Packaging the Streamlit app
Streamlit in Snowflake (warehouse runtime) imports only files located under the app's source folder, with the entrypoint at its root. The repository keeps modules in `ai_rag/python/` for reuse and testing; deployment copies them **flat** next to `streamlit_app.py`:

```bash
D=@NIFTY50_DB.AI.STREAMLIT_STAGE/nifty50_ai
snow stage copy ai_rag/streamlit/streamlit_app.py      $D/ --overwrite
snow stage copy ai_rag/streamlit/environment.yml       $D/ --overwrite
snow stage copy ai_rag/streamlit/.streamlit/config.toml $D/.streamlit/ --overwrite
snow stage copy "ai_rag/python/*.py"                   $D/ --overwrite
snow stage copy ai_rag/config/ai_config.yaml           $D/ --overwrite
```

Dependencies (`environment.yml`, Snowflake Anaconda channel): Python 3.11, streamlit 1.52.2, plotly 5.24.1, pyyaml, sqlglot 26.3.8, snowflake-snowpark-python, pandas.

Open the app: Snowsight → *Projects → Streamlit → NIFTY50_AI_APP*.

## Running tests
```bash
pip install -r ai_rag/tests/requirements-test.txt
NIFTY50_TEST_ROLE=NIFTY50_AI_APP pytest ai_rag/tests -v    # 49 tests, ~1–2 minutes, ~20 LLM calls
```

## Operations
- Manual refresh: `CALL NIFTY50_DB.AI.SP_REFRESH_AI_LAYER('MANUAL');`
- Pause AI refresh: `ALTER TASK NIFTY50_DB.AI.AI_KNOWLEDGE_REFRESH_TASK SUSPEND;`
- Add documentation: upload to `@AI_DOCS_STAGE`, then run the manual refresh.
- Monitoring: `AI_REFRESH_AUDIT`, `AI_QUERY_LOG`, `AI_RESPONSE_FEEDBACK`; credits in `SNOWFLAKE.ACCOUNT_USAGE.METERING_HISTORY` (`AI_SERVICES`, `CORTEX_SEARCH`), see `09_validate_ai_pipeline.sql`.

## Cost notes
- Cortex Search: serving cost while the service is active + embedding cost for changed rows only; `TARGET_LAG = '1 day'`. Suspend serving with `ALTER CORTEX SEARCH SERVICE … SUSPEND SERVING` when unused.
- AI_COMPLETE: two calls per question (router + answer). Switch `models.router` to a smaller model to reduce cost.
- Refresh task starts a warehouse only when the AI stream has data.

## Common errors and solutions

| Error | Cause | Fix |
|---|---|---|
| `unknown model "…"` / model in legacy state | model retired or not in region | change `models.*` in `ai_config.yaml`; enable cross-region inference |
| `argument 2 to function SYSTEM$CORTEX_SEARCH_QUERY needs to be constant` | SEARCH_PREVIEW query built from a column | pass a literal or bind parameter (the app binds) |
| `Cyclic reference of expressions` in semantic view | metric name equals a column name in the same table | give metrics distinct names (`sector_cagr_pct`) |
| `A metric must directly refer to another aggregate-level expression` | metric uses a raw column | declare the column as a FACT first |
| `Unsupported feature GRANT/REVOKE OWNERSHIP ON STREAMLIT` | Streamlit ownership cannot be transferred | create the app while using role `NIFTY50_AI_APP` (script 10 does this) |
| `Insufficient privileges` inside the app | owner role lacks a grant | grant SELECT to `NIFTY50_AI_APP` (only if the object should be exposed) |
| Document text NULL / missing documents | a NULL column inside string concatenation | wrap with `COALESCE` (see pipeline document) |
| `Generated SQL was rejected by the safety validator` | Analyst SQL touched a non-allow-listed object | expected behaviour; extend `sql.allowed_*` only deliberately |
| Prices for a company start years late | `V_STOCK_DAILY_ENRICHED` does not apply `SYMBOL_ALIAS` | the AI layer uses `CLEAN.VW_STOCK_NORMALIZED` |
