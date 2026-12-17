
-- =============================================================================
-- FILE: 07_fact_tables.sql
-- PROJECT: NIFTY50 STOCK MARKET ANALYTICS
-- LAYER: CLEAN
-- PURPOSE:
--   1. Create EOD staging table
--   2. Create EOD CDC changeset table
--   3. Create affected trading dates table
--   4. Create daily stock fact table
--   5. Create daily sector fact table
-- =============================================================================


-- =============================================================================
-- 00. EXECUTION CONTEXT
-- =============================================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;
USE SCHEMA CLEAN;


-- =============================================================================
-- 01. EOD STAGING TABLE
-- Typed, validated and deduplicated EOD rows.
-- MERGED_AT IS NULL means not yet processed into FACT_STOCK_DAILY.
-- =============================================================================

CREATE TRANSIENT TABLE IF NOT EXISTS CLEAN.STG_EOD (

    BATCH_ID                VARCHAR(60),

    TRADE_DATE              DATE,
    SYMBOL                  VARCHAR(30),
    SOURCE_SYMBOL           VARCHAR(30),
    SERIES                  VARCHAR(5),

    PREV_CLOSE              NUMBER(18,4),
    OPEN_PRICE              NUMBER(18,4),
    HIGH_PRICE              NUMBER(18,4),
    LOW_PRICE               NUMBER(18,4),
    LAST_PRICE              NUMBER(18,4),
    CLOSE_PRICE             NUMBER(18,4),
    VWAP                    NUMBER(18,4),

    VOLUME                  NUMBER(38,0),
    TURNOVER_INR            NUMBER(38,2),
    TRADES                  NUMBER(38,0),

    DELIVERABLE_VOLUME      NUMBER(38,0),
    DELIVERABLE_PCT         NUMBER(9,4),

    DAILY_RETURN            FLOAT,
    RETURN_QUALITY          VARCHAR(10),

    RECORD_ACTION           VARCHAR(10),

    ROW_HASH                VARCHAR(64),
    DUPLICATE_COUNT         NUMBER(10,0),

    REJECT_REASON           VARCHAR(500),

    SOURCE_SYSTEM           VARCHAR(50),
    SOURCE_FILE             VARCHAR(500),

    FILE_ROW_NUMBER         NUMBER(18,0),
    FILE_REGISTERED_AT      TIMESTAMP_NTZ,

    STAGED_AT               TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    MERGED_AT               TIMESTAMP_NTZ

)
COMMENT = 'Typed EOD rows awaiting merge into FACT_STOCK_DAILY';


-- =============================================================================
-- 02. EOD CHANGESET TABLE
-- Classifies staged EOD rows against the current fact.
--
-- CHANGE_TYPE:
--   INSERT
--   UPDATE
--   DELETE
--   UNCHANGED
--   NOOP_DELETE
-- =============================================================================

CREATE TRANSIENT TABLE IF NOT EXISTS CLEAN.STG_EOD_CHANGESET (

    BATCH_ID                VARCHAR(60),

    TRADE_DATE              DATE,
    SYMBOL                  VARCHAR(30),
    SERIES                  VARCHAR(5),

    PREV_CLOSE              NUMBER(18,4),
    OPEN_PRICE              NUMBER(18,4),
    HIGH_PRICE              NUMBER(18,4),
    LOW_PRICE               NUMBER(18,4),
    LAST_PRICE              NUMBER(18,4),
    CLOSE_PRICE             NUMBER(18,4),
    VWAP                    NUMBER(18,4),

    VOLUME                  NUMBER(38,0),
    TURNOVER_INR            NUMBER(38,2),
    TRADES                  NUMBER(38,0),

    DELIVERABLE_VOLUME      NUMBER(38,0),
    DELIVERABLE_PCT         NUMBER(9,4),

    DAILY_RETURN            FLOAT,
    RETURN_QUALITY          VARCHAR(10),

    RECORD_ACTION           VARCHAR(10),

    ROW_HASH                VARCHAR(64),
    OLD_ROW_HASH            VARCHAR(64),

    CHANGE_TYPE             VARCHAR(20),

    SOURCE_SYSTEM           VARCHAR(50),
    SOURCE_FILE             VARCHAR(500)

)
COMMENT = 'Classified EOD change set for the current merge';


-- =============================================================================
-- 03. AFFECTED TRADING DATES
-- Tracks dates that require sector aggregate recalculation.
-- =============================================================================

CREATE TRANSIENT TABLE IF NOT EXISTS CLEAN.STG_AFFECTED_DATES (

    TRADE_DATE              DATE NOT NULL,

    REASON                  VARCHAR(30) NOT NULL,

    CAPTURED_AT             TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),

    PROCESSED_AT            TIMESTAMP_NTZ

)
COMMENT = 'Trading dates impacted by fact or dimension changes';


-- =============================================================================
-- 04. DAILY STOCK FACT
--
-- GRAIN:
--   One row per TRADE_DATE x SYMBOL.
--
-- DAILY_RETURN:
--   CLOSE_PRICE / PREV_CLOSE - 1
--
-- IS_DELETED:
--   Soft delete flag to preserve source lineage.
-- =============================================================================

CREATE TABLE IF NOT EXISTS CLEAN.FACT_STOCK_DAILY (

    TRADE_DATE              DATE NOT NULL,

    DATE_KEY                NUMBER(8,0) NOT NULL,

    SYMBOL                  VARCHAR(30) NOT NULL,

    SERIES                  VARCHAR(5) NOT NULL,

    PREV_CLOSE              NUMBER(18,4),

    OPEN_PRICE              NUMBER(18,4),
    HIGH_PRICE              NUMBER(18,4),
    LOW_PRICE               NUMBER(18,4),
    LAST_PRICE              NUMBER(18,4),

    CLOSE_PRICE             NUMBER(18,4) NOT NULL,

    VWAP                    NUMBER(18,4),

    VOLUME                  NUMBER(38,0),

    TURNOVER_INR            NUMBER(38,2),

    TRADES                  NUMBER(38,0),

    DELIVERABLE_VOLUME      NUMBER(38,0),

    DELIVERABLE_PCT         NUMBER(9,4),

    DAILY_RETURN            FLOAT,

    RETURN_QUALITY          VARCHAR(10) NOT NULL,

    IS_DELETED              BOOLEAN DEFAULT FALSE NOT NULL,

    ROW_HASH                VARCHAR(64) NOT NULL,

    SOURCE_SYSTEM           VARCHAR(50),

    SOURCE_FILE             VARCHAR(500),

    FIRST_BATCH_ID          VARCHAR(60),

    LAST_BATCH_ID           VARCHAR(60),

    INSERTED_AT             TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),

    UPDATED_AT              TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_FACT_STOCK_DAILY
        PRIMARY KEY (TRADE_DATE, SYMBOL),

    CONSTRAINT FK_FACT_STOCK_DAILY_DATE
        FOREIGN KEY (DATE_KEY)
        REFERENCES CLEAN.DIM_DATE (DATE_KEY)

)
DATA_RETENTION_TIME_IN_DAYS = 7
COMMENT = 'Daily stock trading fact at trade date and symbol grain';


-- =============================================================================
-- 05. DAILY SECTOR FACT
--
-- GRAIN:
--   One row per TRADE_DATE x SECTOR_CODE.
--
-- Uses point-in-time company sector and NIFTY 50 membership.
-- Equal-weighted return methodology.
-- =============================================================================

CREATE TABLE IF NOT EXISTS CLEAN.FACT_SECTOR_DAILY (

    TRADE_DATE              DATE NOT NULL,

    DATE_KEY                NUMBER(8,0) NOT NULL,

    SECTOR_CODE             VARCHAR(30) NOT NULL,

    ACTIVE_STOCKS           NUMBER(5,0) NOT NULL,

    SECTOR_EW_RETURN        FLOAT,

    MARKET_EW_RETURN        FLOAT,

    MARKET_STOCKS           NUMBER(5,0),

    SECTOR_TURNOVER_INR     NUMBER(38,2),

    MARKET_TURNOVER_INR     NUMBER(38,2),

    TURNOVER_SHARE          FLOAT,

    WEIGHTED_CONTRIBUTION   FLOAT,

    UPDATED_AT              TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_FACT_SECTOR_DAILY
        PRIMARY KEY (TRADE_DATE, SECTOR_CODE),

    CONSTRAINT FK_FACT_SECTOR_DAILY_DATE
        FOREIGN KEY (DATE_KEY)
        REFERENCES CLEAN.DIM_DATE (DATE_KEY)

)
COMMENT = 'Daily sector aggregate fact at trade date and sector grain';


-- =============================================================================
-- 06. VALIDATION
-- =============================================================================

SHOW TABLES IN SCHEMA NIFTY50_DB.CLEAN;


-- =============================================================================
-- END OF FILE
-- =============================================================================
