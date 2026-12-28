-- =============================================================================
-- FILE    : 01_validate_eod_source.sql
-- PURPOSE : Validate staged Nifty 50 source data
-- PHASE   : Before DML 10
-- =============================================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;
USE SCHEMA RAW;


-- 1. Verify uploaded file

LIST @RAW.NIFTY_INT_STAGE;


-- 2. Preview source data

SELECT
    t.$1  AS TRADE_DATE,
    t.$2  AS SYMBOL,
    t.$3  AS SERIES,
    t.$4  AS PREV_CLOSE,
    t.$5  AS OPEN_PRICE,
    t.$6  AS HIGH_PRICE,
    t.$7  AS LOW_PRICE,
    t.$8  AS LAST_PRICE,
    t.$9  AS CLOSE_PRICE,
    t.$10 AS VWAP,
    t.$11 AS VOLUME,
    t.$12 AS TURNOVER,
    t.$13 AS TRADES,
    t.$14 AS DELIVERABLE_VOLUME,
    t.$15 AS DELIVERABLE_PCT
FROM @RAW.NIFTY_INT_STAGE/NIFTY50_all.csv
    (FILE_FORMAT => 'RAW.FF_LANDING_CSV') t
LIMIT 10;


-- 3. Check total source records

SELECT COUNT(*) AS TOTAL_SOURCE_RECORDS
FROM @RAW.NIFTY_INT_STAGE/NIFTY50_all.csv
    (FILE_FORMAT => 'RAW.FF_LANDING_CSV');


-- 4. Check target table structure

DESC TABLE RAW.EOD_LANDING;


-- 5. Check CSV file format

DESC FILE FORMAT RAW.FF_LANDING_CSV;


-- 6. Check existing RAW records

SELECT COUNT(*) AS EXISTING_RAW_RECORDS
FROM RAW.EOD_LANDING;