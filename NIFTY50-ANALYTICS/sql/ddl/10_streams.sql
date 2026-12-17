
-- =============================================================================
-- FILE: 10_streams.sql
-- PROJECT: NIFTY50-SNOWFLAKE-ANALYTICS
-- PURPOSE: CHANGE DATA CAPTURE USING SNOWFLAKE STREAMS
-- DATABASE: NIFTY50_DB
-- =============================================================================


-- =============================================================================
-- 0. ENVIRONMENT SETUP
-- =============================================================================

USE ROLE ACCOUNTADMIN;

USE WAREHOUSE NIFTY50_WH;

USE DATABASE NIFTY50_DB;


-- =============================================================================
-- 1. RAW EOD LANDING STREAM
-- Captures newly inserted End-of-Day stock records.
-- APPEND_ONLY = TRUE captures inserted rows only.
-- =============================================================================

CREATE STREAM IF NOT EXISTS RAW.EOD_LANDING_STREAM
    ON TABLE RAW.EOD_LANDING
    APPEND_ONLY = TRUE
    SHOW_INITIAL_ROWS = FALSE;


-- =============================================================================
-- 2. RAW COMPANY LANDING STREAM
-- Captures newly inserted company master records.
-- =============================================================================

CREATE STREAM IF NOT EXISTS RAW.COMPANY_LANDING_STREAM
    ON TABLE RAW.COMPANY_LANDING
    APPEND_ONLY = TRUE
    SHOW_INITIAL_ROWS = FALSE;


-- =============================================================================
-- 3. CLEAN STOCK FACT STREAM
-- Captures INSERT, UPDATE and DELETE changes.
-- =============================================================================

CREATE STREAM IF NOT EXISTS CLEAN.FACT_STOCK_DAILY_STREAM
    ON TABLE CLEAN.FACT_STOCK_DAILY
    APPEND_ONLY = FALSE
    SHOW_INITIAL_ROWS = FALSE;


-- =============================================================================
-- 4. CLEAN COMPANY DIMENSION STREAM
-- Captures INSERT, UPDATE and DELETE changes.
-- =============================================================================

CREATE STREAM IF NOT EXISTS CLEAN.DIM_COMPANY_STREAM
    ON TABLE CLEAN.DIM_COMPANY
    APPEND_ONLY = FALSE
    SHOW_INITIAL_ROWS = FALSE;


-- =============================================================================
-- 5. VALIDATE RAW STREAMS
-- =============================================================================

SHOW STREAMS IN SCHEMA NIFTY50_DB.RAW;


-- =============================================================================
-- 6. VALIDATE CLEAN STREAMS
-- =============================================================================

SHOW STREAMS IN SCHEMA NIFTY50_DB.CLEAN;


-- =============================================================================
-- 7. DISPLAY ALL STREAMS IN THE DATABASE
-- =============================================================================

SHOW STREAMS IN DATABASE NIFTY50_DB;


-- =============================================================================
-- 8. STREAM METADATA VALIDATION
-- RESULT_SCAN READS THE RESULT OF THE IMMEDIATELY PRECEDING SHOW COMMAND.
-- =============================================================================

SELECT
    "database_name" AS DATABASE_NAME,
    "schema_name" AS SCHEMA_NAME,
    "name" AS STREAM_NAME,
    "table_name" AS SOURCE_TABLE,
    "stale" AS IS_STALE,
    "mode" AS STREAM_MODE,
    "created_on" AS CREATED_ON
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))
WHERE "schema_name" IN ('RAW', 'CLEAN')
AND "name" IN
(
    'EOD_LANDING_STREAM',
    'COMPANY_LANDING_STREAM',
    'FACT_STOCK_DAILY_STREAM',
    'DIM_COMPANY_STREAM'
)
ORDER BY SCHEMA_NAME, STREAM_NAME;


-- =============================================================================
-- 9. EXPECTED STREAM COUNT
-- =============================================================================

SELECT
    COUNT(*) AS TOTAL_STREAMS
FROM
(
    SELECT
        "name" AS STREAM_NAME
    FROM TABLE(RESULT_SCAN(LAST_QUERY_ID(-2)))
    WHERE "schema_name" IN ('RAW', 'CLEAN')
    AND "name" IN
    (
        'EOD_LANDING_STREAM',
        'COMPANY_LANDING_STREAM',
        'FACT_STOCK_DAILY_STREAM',
        'DIM_COMPANY_STREAM'
    )
);


-- =============================================================================
-- END OF FILE 10
-- =============================================================================
