# NIFTY50 AI — Stock Market Intelligence Assistant

An AI layer on top of the NIFTY 50 Stock Market Analytics project, built entirely inside Snowflake: **Cortex Search** (RAG retrieval), **Cortex Analyst** (text-to-SQL over a semantic view), **AI_COMPLETE** (grounded answers) and **Streamlit in Snowflake** (5-page app). It reads the existing RAW → CLEAN → ANALYTICS → STRATEGY → UTIL pipeline without modifying it.

```
User question → Guardrails → Intent router → Cortex Search and/or SQL (templates | Cortex Analyst + validator)
             → AI_COMPLETE (evidence only) → answer + citations + chart + SQL → Streamlit
```

## Folder structure

```
ai_rag/
  sql/        00_ai_prerequisite_checks.sql … 10_deploy_streamlit.sql   (run in order)
  python/     snowflake_session.py  knowledge_retriever.py  analyst_service.py
              query_router.py  llm_service.py  guardrails.py  ai_logger.py
  streamlit/  streamlit_app.py  environment.yml  .streamlit/config.toml
  config/     ai_config.yaml
  tests/      conftest.py  test_retrieval.py  test_analytical_queries.py  test_grounded_answers.py
  docs/       ai_architecture.md  rag_workflow.md  deployment_guide.md  user_guide.md
```

## Snowflake objects created (all in `NIFTY50_DB.AI`)

| Type | Name |
|---|---|
| Roles | `NIFTY50_AI_ADMIN` (writes AI layer), `NIFTY50_AI_APP` (app owner, least privilege) |
| Tables | `AI_KNOWLEDGE_BASE`, `AI_DOCUMENT_CHUNKS`, `AI_CURATED_DOCUMENTS`, `AI_STAGED_DOCUMENTS`, `AI_QUERY_LOG`, `AI_RESPONSE_FEEDBACK`, `AI_REFRESH_AUDIT` |
| Views | `V_KB_SOURCE`, `V_CDC_CHANGE_SUMMARY`, `V_DQ_REJECTION_SUMMARY` |
| Cortex | `NIFTY50_CORTEX_SEARCH`, `NIFTY50_SEMANTIC_VIEW` |
| Procedures | `SP_SYNC_KNOWLEDGE_BASE`, `SP_LOAD_STAGED_DOCUMENTS`, `SP_BUILD_DOCUMENT_CHUNKS`, `SP_REFRESH_AI_LAYER` |
| Pipeline | `AI_BATCH_AUDIT_STREAM` (dedicated), `AI_KNOWLEDGE_REFRESH_TASK` (19:45 IST) |
| Stages | `AI_DOCS_STAGE` (documentation), `STREAMLIT_STAGE` (app source) |
| App | Streamlit `NIFTY50_AI_APP` |

## Quick start
1. Run `sql/00` → `sql/09` in Snowsight Workspaces (role ACCOUNTADMIN, warehouse NIFTY50_WH); upload `docs/*.md` to `@AI_DOCS_STAGE` before `04`.
2. Upload the app files and run `sql/10_deploy_streamlit.sql` (see `docs/deployment_guide.md`).
3. Open *Projects → Streamlit → NIFTY50_AI_APP*.
4. Tests: `NIFTY50_TEST_ROLE=NIFTY50_AI_APP pytest ai_rag/tests -v`.

## Design decisions
- **Numbers come from SQL, never from vector search.** 16 parameterized templates cover the common questions; Cortex Analyst handles the long tail and its SQL must pass a read-only allow-list validator.
- **Hash-based incremental refresh** catches historical corrections older than the watermark; only changed documents are re-chunked and re-embedded.
- **No consumption of production streams**; the AI layer has its own stream on `UTIL.BATCH_AUDIT`.
- **No persistent chat history**: conversations live in session state only; logs store metadata and a truncated question.
- Price history uses `CLEAN.VW_STOCK_NORMALIZED` (old symbols mapped via `SYMBOL_ALIAS`); `V_STOCK_DAILY_ENRICHED` does not apply aliases, so it starts later for renamed companies such as Infosys.
- `STRATEGY.V_CURRENT_REBALANCE_SIGNAL` is excluded: it fails to compile (`invalid identifier H.SYMBOL`) and belongs to the empty legacy symbol-level strategy model.

## Limitations
- Data covers 2000-01-03 → 2021-04-30; market eras 7–8 have no data.
- Benchmark is an equal-weight basket, not the official NIFTY 50 index; prices are not split-adjusted in the normalized view.
- No company fundamentals, dividends or news are available, by design.
