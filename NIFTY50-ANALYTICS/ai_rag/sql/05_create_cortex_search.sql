-- =============================================================================
-- 05_create_cortex_search.sql
-- Purpose : Create the Cortex Search service over AI_DOCUMENT_CHUNKS.
--   * ON SEARCH_TEXT               -> column that is embedded + keyword-indexed
--   * ATTRIBUTES                   -> columns usable in filters (@eq, @and ...)
--   * EMBEDDING_MODEL              -> snowflake-arctic-embed-l-v2.0 (multilingual, 1024 dims)
--   * TARGET_LAG = '1 day'         -> max staleness; refresh is incremental and
--                                     driven by change tracking on the source table
--   * WAREHOUSE = NIFTY50_WH       -> used for refreshes only (queries are serverless)
-- Snowflake manages embeddings and the vector index: no external vector DB.
-- Idempotent: CREATE ... IF NOT EXISTS. To change the definition, use
-- CREATE OR REPLACE deliberately (forces a full re-index).
-- Run as  : ACCOUNTADMIN or NIFTY50_AI_ADMIN.
-- =============================================================================
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE SCHEMA NIFTY50_DB.AI;

CREATE CORTEX SEARCH SERVICE IF NOT EXISTS NIFTY50_CORTEX_SEARCH
  ON SEARCH_TEXT
  ATTRIBUTES DOCUMENT_TYPE, SECTOR_CODE, COMPANY_SYMBOL, STRATEGY_ID, SOURCE_TABLE
  WAREHOUSE = NIFTY50_WH
  TARGET_LAG = '1 day'
  EMBEDDING_MODEL = 'snowflake-arctic-embed-l-v2.0'
  COMMENT = 'Hybrid (vector + keyword) search over NIFTY50 knowledge chunks'
AS
SELECT
    SEARCH_TEXT,
    CHUNK_ID,
    DOCUMENT_ID,
    CHUNK_INDEX,
    CHUNK_COUNT,
    CHUNK_TEXT,
    TITLE,
    DOCUMENT_TYPE,
    SOURCE_SCHEMA,
    SOURCE_TABLE,
    SOURCE_KEY,
    SECTOR_CODE,
    COMPANY_SYMBOL,
    STRATEGY_ID,
    AS_OF_DATE::STRING AS AS_OF_DATE
FROM NIFTY50_DB.AI.AI_DOCUMENT_CHUNKS;

GRANT USAGE ON CORTEX SEARCH SERVICE NIFTY50_CORTEX_SEARCH TO ROLE NIFTY50_AI_APP;

-- Status: SERVING_STATE should be ACTIVE and INDEXING_STATE should be RUNNING
SHOW CORTEX SEARCH SERVICES IN SCHEMA NIFTY50_DB.AI;
DESCRIBE CORTEX SEARCH SERVICE NIFTY50_CORTEX_SEARCH;

-- Test 1: descriptive question (expect AUDIT_WATERMARK / INCREMENTAL_CDC chunks first)
SELECT f.value:TITLE::STRING AS title, f.value:DOCUMENT_TYPE::STRING AS doc_type, f.value:CHUNK_ID::STRING AS chunk_id
FROM TABLE(FLATTEN(PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
    'NIFTY50_DB.AI.NIFTY50_CORTEX_SEARCH',
    '{"query": "difference between stream offsets, watermarks and file manifests",
      "columns": ["TITLE", "DOCUMENT_TYPE", "CHUNK_ID"], "limit": 5}'))['results'])) f;

-- Test 2: metadata filter (only IT sector documents)
SELECT f.value:TITLE::STRING AS title, f.value:SECTOR_CODE::STRING AS sector
FROM TABLE(FLATTEN(PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
    'NIFTY50_DB.AI.NIFTY50_CORTEX_SEARCH',
    '{"query": "volatility and drawdown", "columns": ["TITLE", "SECTOR_CODE"],
      "filter": {"@eq": {"SECTOR_CODE": "IT"}}, "limit": 5}'))['results'])) f;

-- Test 3: company + document type filter
SELECT f.value:TITLE::STRING AS title, f.value:CHUNK_TEXT::STRING AS text
FROM TABLE(FLATTEN(PARSE_JSON(SNOWFLAKE.CORTEX.SEARCH_PREVIEW(
    'NIFTY50_DB.AI.NIFTY50_CORTEX_SEARCH',
    '{"query": "Infosys performance", "columns": ["TITLE", "CHUNK_TEXT"],
      "filter": {"@and": [{"@eq": {"COMPANY_SYMBOL": "INFY"}}, {"@eq": {"DOCUMENT_TYPE": "COMPANY_PERFORMANCE"}}]},
      "limit": 3}'))['results'])) f;
