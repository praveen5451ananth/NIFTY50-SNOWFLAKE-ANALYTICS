-- =============================================================================
-- 09_validate_ai_pipeline.sql
-- Purpose : End-to-end validation of the AI layer. Every check returns a
--           CHECK_NAME / STATUS (PASS/FAIL) / DETAIL row. Section 3 performs a
--           reversible change on an AI-owned table only (never business data).
-- Run as  : ACCOUNTADMIN or NIFTY50_AI_ADMIN.
-- =============================================================================
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE SCHEMA NIFTY50_DB.AI;

-- 1. Structural checks
SELECT 'kb_has_all_categories' AS check_name,
       IFF(COUNT(DISTINCT document_type) >= 15, 'PASS', 'FAIL') AS status,
       COUNT(DISTINCT document_type) || ' document types' AS detail
FROM AI_KNOWLEDGE_BASE WHERE is_active
UNION ALL
SELECT 'every_company_has_profile',
       IFF(COUNT(*) = 0, 'PASS', 'FAIL'), COUNT(*) || ' companies missing'
FROM NIFTY50_DB.CLEAN.V_DIM_COMPANY_CURRENT c
WHERE NOT EXISTS (SELECT 1 FROM AI_KNOWLEDGE_BASE k WHERE k.document_id = 'COMPANY_PROFILE:' || c.symbol AND k.is_active)
UNION ALL
SELECT 'every_active_doc_chunked',
       IFF(COUNT(*) = 0, 'PASS', 'FAIL'), COUNT(*) || ' docs without chunks'
FROM AI_KNOWLEDGE_BASE k
WHERE k.is_active AND NOT EXISTS (SELECT 1 FROM AI_DOCUMENT_CHUNKS c WHERE c.document_id = k.document_id)
UNION ALL
SELECT 'no_duplicate_chunks', IFF(COUNT(*) = 0, 'PASS', 'FAIL'), COUNT(*) || ' duplicates'
FROM (SELECT chunk_id FROM AI_DOCUMENT_CHUNKS GROUP BY 1 HAVING COUNT(*) > 1)
UNION ALL
SELECT 'no_stale_chunks', IFF(COUNT(*) = 0, 'PASS', 'FAIL'), COUNT(*) || ' stale chunks'
FROM AI_DOCUMENT_CHUNKS c
WHERE NOT EXISTS (SELECT 1 FROM AI_KNOWLEDGE_BASE k WHERE k.document_id = c.document_id AND k.is_active AND k.content_hash = c.content_hash)
UNION ALL
SELECT 'kb_numbers_match_source',
       IFF(COUNT_IF(NOT CONTAINS(k.content, 'CAGR: ' || ROUND(s.cagr_pct, 2) || '%')) = 0, 'PASS', 'FAIL'),
       COUNT(*) || ' sector documents compared with ANALYTICS.SECTOR_SCORECARD'
FROM AI_KNOWLEDGE_BASE k
JOIN NIFTY50_DB.ANALYTICS.SECTOR_SCORECARD s ON k.document_id = 'SECTOR_PERFORMANCE:' || s.sector_code
UNION ALL
SELECT 'semantic_view_rebalances_match_scorecard',
       IFF(COUNT_IF(a.executed_rebalances <> a.strategy_rebalances_executed) = 0, 'PASS', 'FAIL'),
       LISTAGG(a.strategy_id || '=' || a.executed_rebalances, ', ')
FROM SEMANTIC_VIEW(NIFTY50_SEMANTIC_VIEW
       DIMENSIONS strategies.strategy_id
       METRICS rebalance_events.executed_rebalances, strategy_scorecard.strategy_rebalances_executed) a
UNION ALL
SELECT 'latest_refresh_succeeded',
       IFF(MAX_BY(status, started_at) = 'SUCCESS', 'PASS', 'FAIL'), MAX_BY(status, started_at) || ' at ' || MAX(started_at)
FROM AI_REFRESH_AUDIT;

SHOW STREAMS LIKE 'AI_BATCH_AUDIT_STREAM' IN SCHEMA NIFTY50_DB.AI;

-- 2. Retrieval checks (expected document must appear in the top 3).
--    SEARCH_PREVIEW requires a constant query string, so each test is a literal.
SELECT 'retrieval: Explain the difference between stream offsets, watermarks and file manifests' AS check_name,
       IFF(ARRAY_CONTAINS('CONCEPT:STREAM_WATERMARK_MANIFEST'::VARIANT, TRANSFORM(PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW('NIFTY50_DB.AI.NIFTY50_CORTEX_SEARCH',
           '{"query": "Explain the difference between stream offsets, watermarks and file manifests", "columns": ["DOCUMENT_ID"], "limit": 3}'))['results'], r VARIANT -> r:DOCUMENT_ID)),
           'PASS', 'FAIL') AS status,
       'CONCEPT:STREAM_WATERMARK_MANIFEST expected in top 3' AS detail
UNION ALL
SELECT 'retrieval: How is the Sharpe ratio calculated in this project?' AS check_name,
       IFF(ARRAY_CONTAINS('CONCEPT:METRICS'::VARIANT, TRANSFORM(PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW('NIFTY50_DB.AI.NIFTY50_CORTEX_SEARCH',
           '{"query": "How is the Sharpe ratio calculated in this project?", "columns": ["DOCUMENT_ID"], "limit": 3}'))['results'], r VARIANT -> r:DOCUMENT_ID)),
           'PASS', 'FAIL') AS status,
       'CONCEPT:METRICS expected in top 3' AS detail
UNION ALL
SELECT 'retrieval: Why did the IT_HC_5050 portfolio require rebalancing?' AS check_name,
       IFF(ARRAY_CONTAINS('REBALANCING:IT_HC_5050'::VARIANT, TRANSFORM(PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW('NIFTY50_DB.AI.NIFTY50_CORTEX_SEARCH',
           '{"query": "Why did the IT_HC_5050 portfolio require rebalancing?", "columns": ["DOCUMENT_ID"], "limit": 3}'))['results'], r VARIANT -> r:DOCUMENT_ID)),
           'PASS', 'FAIL') AS status,
       'REBALANCING:IT_HC_5050 expected in top 3' AS detail
UNION ALL
SELECT 'retrieval: Infosys company profile' AS check_name,
       IFF(ARRAY_CONTAINS('COMPANY_PROFILE:INFY'::VARIANT, TRANSFORM(PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW('NIFTY50_DB.AI.NIFTY50_CORTEX_SEARCH',
           '{"query": "Infosys company profile", "columns": ["DOCUMENT_ID"], "limit": 3}'))['results'], r VARIANT -> r:DOCUMENT_ID)),
           'PASS', 'FAIL') AS status,
       'COMPANY_PROFILE:INFY expected in top 3' AS detail
UNION ALL
SELECT 'retrieval: Is the benchmark the official NIFTY 50 index?' AS check_name,
       IFF(ARRAY_CONTAINS('CONCEPT:BENCHMARK'::VARIANT, TRANSFORM(PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW('NIFTY50_DB.AI.NIFTY50_CORTEX_SEARCH',
           '{"query": "Is the benchmark the official NIFTY 50 index?", "columns": ["DOCUMENT_ID"], "limit": 3}'))['results'], r VARIANT -> r:DOCUMENT_ID)),
           'PASS', 'FAIL') AS status,
       'CONCEPT:BENCHMARK expected in top 3' AS detail;

-- 3. Historical-correction simulation on an AI-owned table (reversible)
--    Changing a document must re-chunk exactly that document and nothing else.
UPDATE AI_CURATED_DOCUMENTS SET content = content || ' [validation marker]'
WHERE document_id = 'CONCEPT:GLOSSARY_DATA';
CALL SP_REFRESH_AI_LAYER('VALIDATION_CHANGE');
SELECT 'incremental_rechunk_only_changed_doc' AS check_name,
       IFF(docs_updated = 1 AND docs_inserted = 0 AND chunks_deleted = 1 AND chunks_inserted = 1, 'PASS', 'FAIL') AS status,
       'updated=' || docs_updated || ' chunks_deleted=' || chunks_deleted || ' chunks_inserted=' || chunks_inserted AS detail
FROM AI_REFRESH_AUDIT WHERE triggered_by = 'VALIDATION_CHANGE' ORDER BY started_at DESC LIMIT 1;
UPDATE AI_CURATED_DOCUMENTS SET content = REPLACE(content, ' [validation marker]', '')
WHERE document_id = 'CONCEPT:GLOSSARY_DATA';
CALL SP_REFRESH_AI_LAYER('VALIDATION_REVERT');

-- 4. LLM grounding smoke test (expects a refusal-style answer: no data for 2023)
SELECT AI_COMPLETE('claude-sonnet-4-5',
  'Answer ONLY from the context. If the context does not contain the answer, say: The available data does not support an answer.\n'
  || 'Context: ' || (SELECT content FROM AI_KNOWLEDGE_BASE WHERE document_id = 'MARKET_ERA:7')
  || '\nQuestion: What was the IT sector return in 2023?') AS grounded_answer;

-- 5. Monitoring
SELECT DATE_TRUNC('day', created_at) AS day, intent, status, COUNT(*) AS questions,
       ROUND(AVG(latency_ms)) AS avg_latency_ms
FROM AI_QUERY_LOG GROUP BY 1, 2, 3 ORDER BY 1 DESC, 4 DESC;

SELECT rating, COUNT(*) FROM AI_RESPONSE_FEEDBACK GROUP BY 1;

-- Cortex credit usage for the account (ACCOUNT_USAGE latency up to a few hours)
SELECT service_type, DATE_TRUNC('day', start_time) AS day, ROUND(SUM(credits_used), 4) AS credits
FROM SNOWFLAKE.ACCOUNT_USAGE.METERING_HISTORY
WHERE service_type IN ('AI_SERVICES', 'CORTEX_SEARCH') AND start_time >= DATEADD('day', -30, CURRENT_TIMESTAMP())
GROUP BY 1, 2 ORDER BY 2 DESC;
