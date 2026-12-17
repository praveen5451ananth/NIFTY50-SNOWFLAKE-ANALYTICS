-- USE ROLE ACCOUNTADMIN;
-- USE WAREHOUSE NIFTY50_WH;
-- USE DATABASE NIFTY50_DB;
-- USE SCHEMA RAW;

-- SHOW STAGES IN SCHEMA RAW;

-- DESC TABLE RAW.EOD_LANDING;

-- DESC FILE FORMAT RAW.FF_LANDING_CSV;

-- SHOW STREAMS IN SCHEMA RAW;

-- LIST @RAW.NIFTY_INT_STAGE;

-- SHOW STAGES IN SCHEMA NIFTY50_DB.RAW;

-- DESC TABLE NIFTY50_DB.RAW.EOD_LANDING;

-- =============================================================================
-- PROJECT : NIFTY 50 STOCK MARKET ANALYTICS
-- FILE    : 10_copy_eod_to_raw.sql
-- PURPOSE : Batch ingestion of historical stock market data
-- SOURCE  : RAW.NIFTY_INT_STAGE
-- TARGET  : RAW.EOD_LANDING
-- METHOD  : COPY INTO
-- =============================================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;
USE SCHEMA RAW;


-- =============================================================================
-- 1. VERIFY STAGED FILES
-- =============================================================================

LIST @RAW.NIFTY_INT_STAGE;


-- =============================================================================
-- 2. LOAD ONE BATCH INTO RAW LANDING TABLE
-- Replace eod_batch_001.csv with the actual prepared filename.
-- =============================================================================

COPY INTO RAW.EOD_LANDING (
    TRADE_DATE,
    SYMBOL,
    SERIES,
    PREV_CLOSE,
    OPEN_PRICE,
    HIGH_PRICE,
    LOW_PRICE,
    LAST_PRICE,
    CLOSE_PRICE,
    VWAP,
    VOLUME,
    TURNOVER_INR,
    TRADES,
    DELIVERABLE_VOLUME,
    DELIVERABLE_PCT,
    RECORD_ACTION,
    SOURCE_SYSTEM,
    SOURCE_FILE,
    FILE_ROW_NUMBER
)

FROM (
    SELECT
        t.$1,
        t.$2,
        t.$3,
        t.$4,
        t.$5,
        t.$6,
        t.$7,
        t.$8,
        t.$9,
        t.$10,
        t.$11,
        t.$12,
        t.$13,
        t.$14,
        t.$15,
        t.$16,
        t.$17,
        METADATA$FILENAME,
        METADATA$FILE_ROW_NUMBER

    FROM @RAW.NIFTY_INT_STAGE t
)

FILES = ('eod_batch_001.csv')

FILE_FORMAT = (
    FORMAT_NAME = 'RAW.FF_LANDING_CSV'
)

ON_ERROR = 'ABORT_STATEMENT'

FORCE = FALSE;


-- =============================================================================
-- 3. VERIFY TOTAL LOADED RECORDS
-- =============================================================================

SELECT COUNT(*) AS TOTAL_RECORDS
FROM RAW.EOD_LANDING;


-- =============================================================================
-- 4. VERIFY SAMPLE RECORDS
-- =============================================================================

SELECT *
FROM RAW.EOD_LANDING
LIMIT 20;


-- =============================================================================
-- 5. VERIFY FILE-WISE RECORD COUNT
-- =============================================================================

SELECT
    SOURCE_FILE,
    COUNT(*) AS TOTAL_RECORDS,
    MIN(LOADED_AT) AS FIRST_LOADED_AT,
    MAX(LOADED_AT) AS LAST_LOADED_AT
FROM RAW.EOD_LANDING
GROUP BY SOURCE_FILE
ORDER BY LAST_LOADED_AT DESC;


-- =============================================================================
-- 6. VERIFY STOCK-WISE RECORD COUNT
-- =============================================================================

SELECT
    SYMBOL,
    COUNT(*) AS TOTAL_RECORDS,
    MIN(TRADE_DATE) AS START_DATE,
    MAX(TRADE_DATE) AS END_DATE
FROM RAW.EOD_LANDING
GROUP BY SYMBOL
ORDER BY SYMBOL;


-- =============================================================================
-- 7. VERIFY LOAD HISTORY
-- =============================================================================

SELECT *
FROM TABLE(
    NIFTY50_DB.INFORMATION_SCHEMA.COPY_HISTORY(
        TABLE_NAME => 'RAW.EOD_LANDING',
        START_TIME => DATEADD('DAY', -1, CURRENT_TIMESTAMP())
    )
)
ORDER BY LAST_LOAD_TIME DESC;


-- =============================================================================
-- 8. VERIFY CDC STREAM
-- =============================================================================

SELECT SYSTEM$STREAM_HAS_DATA(
    'NIFTY50_DB.RAW.EOD_LANDING_STREAM'
) AS HAS_NEW_DATA;


SELECT *
FROM RAW.EOD_LANDING_STREAM
LIMIT 20;


-- =============================================================================
-- END OF DML 10
-- =============================================================================