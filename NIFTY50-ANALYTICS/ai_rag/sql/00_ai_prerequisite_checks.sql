-- =============================================================================
-- 00_ai_prerequisite_checks.sql
-- Purpose : Read-only checks run BEFORE building the AI layer.
--           Confirms existing objects, data ranges, Cortex model availability,
--           privileges and streams. Safe to re-run at any time (no DDL / DML).
-- Run in  : Snowsight > Projects > Workspaces > SQL file, role ACCOUNTADMIN
--           (or any role with SELECT on NIFTY50_DB) and warehouse NIFTY50_WH.
-- =============================================================================
USE WAREHOUSE NIFTY50_WH;

-- 1. Account / region / role context
SELECT CURRENT_ACCOUNT() AS account, CURRENT_REGION() AS region,
       CURRENT_ROLE() AS role, CURRENT_WAREHOUSE() AS warehouse;

-- 2. Cross-region inference (needed for models not hosted in your region)
SHOW PARAMETERS LIKE 'CORTEX_ENABLED_CROSS_REGION' IN ACCOUNT;

-- 3. Who can call Cortex functions (CORTEX_USER is granted to PUBLIC by default)
SHOW GRANTS OF DATABASE ROLE SNOWFLAKE.CORTEX_USER;

-- 4. Model smoke tests (each returns 'OK'; an error means the model is unavailable)
SELECT AI_COMPLETE('claude-sonnet-4-5', 'Reply with OK') AS primary_model;
SELECT AI_COMPLETE('llama3.1-70b', 'Reply with OK') AS fallback_model;
SELECT VECTOR_COSINE_SIMILARITY(
         AI_EMBED('snowflake-arctic-embed-l-v2.0', 'IT sector return'),
         AI_EMBED('snowflake-arctic-embed-l-v2.0', 'technology stocks performance')) AS embed_similarity;

-- 5. Existing project objects (expected ~49 objects across 5 schemas)
SELECT table_schema, table_name, table_type, row_count
FROM NIFTY50_DB.INFORMATION_SCHEMA.TABLES
WHERE table_schema IN ('RAW', 'CLEAN', 'ANALYTICS', 'STRATEGY', 'UTIL', 'AI')
ORDER BY 1, 2;

-- 6. Column inventory for every object the AI layer reads
SELECT table_schema || '.' || table_name AS object_name,
       LISTAGG(column_name || ':' || data_type, ', ')
         WITHIN GROUP (ORDER BY ordinal_position) AS columns
FROM NIFTY50_DB.INFORMATION_SCHEMA.COLUMNS
WHERE table_schema IN ('RAW', 'CLEAN', 'ANALYTICS', 'STRATEGY', 'UTIL')
  AND table_name NOT LIKE 'STG%' AND table_name NOT LIKE 'BACKUP%'
GROUP BY 1 ORDER BY 1;

-- 7. Data profile: ranges, identifiers and unit conventions
SELECT 'stock_range' AS k, MIN(trade_date) || ' .. ' || MAX(trade_date)
         || ' / symbols=' || COUNT(DISTINCT symbol) AS v
FROM NIFTY50_DB.CLEAN.FACT_STOCK_DAILY
UNION ALL SELECT 'sectors', LISTAGG(sector_code, ', ') FROM NIFTY50_DB.CLEAN.DIM_SECTOR
UNION ALL SELECT 'strategies', LISTAGG(strategy_id, ', ') FROM NIFTY50_DB.STRATEGY.DIM_SECTOR_STRATEGY
UNION ALL SELECT 'watermark', LISTAGG(pipeline_name || '=' || watermark_date, '; ') FROM NIFTY50_DB.UTIL.LOAD_WATERMARK
UNION ALL SELECT 'pct_columns_are_percent (expect > 1)', MAX(cagr_pct)::STRING FROM NIFTY50_DB.ANALYTICS.SECTOR_SCORECARD
UNION ALL SELECT 'weights_are_fractions (expect < 1)', MAX(actual_weight)::STRING FROM NIFTY50_DB.STRATEGY.FACT_PORTFOLIO_HOLDING_DAILY;

-- 8. Existing production streams. The AI layer must NEVER consume these.
SHOW STREAMS IN DATABASE NIFTY50_DB;

-- 9. Existing tasks (the AI refresh task is scheduled after the daily pipeline)
SHOW TASKS IN DATABASE NIFTY50_DB;

-- 10. Warehouse used by the AI layer
SHOW WAREHOUSES LIKE 'NIFTY50_WH';

-- 11. Known issue: this legacy view fails to compile (invalid identifier H.SYMBOL)
--     and is intentionally excluded from the AI layer. Uncomment to reproduce.
-- SELECT * FROM NIFTY50_DB.STRATEGY.V_CURRENT_REBALANCE_SIGNAL LIMIT 1;


