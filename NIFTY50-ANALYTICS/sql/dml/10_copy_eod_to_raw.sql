-- =============================================================================
-- DML 10 | INITIAL HISTORICAL DATA INGESTION
-- Source : Kaggle NIFTY50_all.csv
-- Stage  : RAW.NIFTY_INT_STAGE
-- Target : RAW.EOD_LANDING
-- =============================================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;
USE SCHEMA RAW;


-- 1. Verify source file

LIST @RAW.NIFTY_INT_STAGE;


-- 2. Load historical stock data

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
        'UPSERT',
        'KAGGLE',
        METADATA$FILENAME,
        METADATA$FILE_ROW_NUMBER

    FROM @RAW.NIFTY_INT_STAGE t
)

FILES = ('NIFTY50_all.csv')

FILE_FORMAT = (
    FORMAT_NAME = 'RAW.FF_LANDING_CSV'
)

ON_ERROR = 'ABORT_STATEMENT'
FORCE = FALSE;


-- 3. Validate loaded records

SELECT COUNT(*) AS TOTAL_RAW_RECORDS
FROM RAW.EOD_LANDING;


-- 4. Preview loaded records

SELECT *
FROM RAW.EOD_LANDING
LIMIT 10;


-- 5. Validate historical date range

SELECT
    COUNT(*) AS TOTAL_RECORDS,
    COUNT(DISTINCT SYMBOL) AS TOTAL_SYMBOLS,
    MIN(TRADE_DATE) AS START_DATE,
    MAX(TRADE_DATE) AS END_DATE
FROM RAW.EOD_LANDING;


-- 6. Verify CDC stream

SELECT SYSTEM$STREAM_HAS_DATA(
    'NIFTY50_DB.RAW.EOD_LANDING_STREAM'
) AS CDC_HAS_DATA;


-- =============================================================================
-- END OF DML 10
-- =============================================================================