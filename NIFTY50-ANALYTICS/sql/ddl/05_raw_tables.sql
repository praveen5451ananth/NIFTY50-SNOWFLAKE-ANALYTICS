
-- =============================================================================
-- DDL 05 | RAW LANDING TABLES
-- Project : NIFTY50 Stock Market Analytics
-- Execute as : ACCOUNTADMIN
--
-- Design:
--   RAW tables preserve incoming source values.
--   Type conversion and validation happen in CLEAN.
--   Raw records are not updated by the normal ingestion pipeline.
-- =============================================================================

USE ROLE ACCOUNTADMIN;

USE DATABASE NIFTY50_DB;

-- =============================================================================
-- 1. END-OF-DAY STOCK PRICE LANDING TABLE
-- One row per trading date, symbol and series.
-- =============================================================================

CREATE TABLE IF NOT EXISTS NIFTY50_DB.RAW.EOD_LANDING
(
    -- Trading information
    TRADE_DATE          VARCHAR(30),
    SYMBOL              VARCHAR(50),
    SERIES              VARCHAR(20),

    -- Price information
    PREV_CLOSE          VARCHAR(50),
    OPEN_PRICE          VARCHAR(50),
    HIGH_PRICE          VARCHAR(50),
    LOW_PRICE           VARCHAR(50),
    LAST_PRICE          VARCHAR(50),
    CLOSE_PRICE         VARCHAR(50),
    VWAP                VARCHAR(50),

    -- Trading volume and turnover
    VOLUME              VARCHAR(50),
    TURNOVER_INR        VARCHAR(50),
    TRADES              VARCHAR(50),
    DELIVERABLE_VOLUME  VARCHAR(50),
    DELIVERABLE_PCT     VARCHAR(50),

    -- CDC / source information
    RECORD_ACTION       VARCHAR(20),
    SOURCE_SYSTEM       VARCHAR(100),

    -- File load metadata
    SOURCE_FILE         VARCHAR(500),
    FILE_ROW_NUMBER     NUMBER(18,0),

    -- Audit timestamp
    LOADED_AT           TIMESTAMP_NTZ
                        DEFAULT CURRENT_TIMESTAMP()
)
DATA_RETENTION_TIME_IN_DAYS = 7
COMMENT = 'Raw daily NIFTY50 stock price landing data';

-- =============================================================================
-- 2. COMPANY MASTER LANDING TABLE
-- One row per company snapshot and symbol.
-- =============================================================================

CREATE TABLE IF NOT EXISTS NIFTY50_DB.RAW.COMPANY_LANDING
(
    -- Snapshot information
    SNAPSHOT_DATE       VARCHAR(30),
    SNAPSHOT_TYPE       VARCHAR(50),

    -- Company information
    SYMBOL              VARCHAR(50),
    COMPANY_NAME        VARCHAR(300),
    NSE_INDUSTRY        VARCHAR(200),
    SECTOR_CODE         VARCHAR(100),
    ISIN                VARCHAR(50),

    -- Index membership
    IS_INDEX_MEMBER     VARCHAR(20),

    -- Source information
    SOURCE_SYSTEM       VARCHAR(100),

    -- File load metadata
    SOURCE_FILE         VARCHAR(500),
    FILE_ROW_NUMBER     NUMBER(18,0),

    -- Audit timestamp
    LOADED_AT           TIMESTAMP_NTZ
                        DEFAULT CURRENT_TIMESTAMP()
)
DATA_RETENTION_TIME_IN_DAYS = 7
COMMENT = 'Raw NIFTY50 company master and index membership snapshots';

-- =============================================================================
-- 3. VERIFY RAW TABLES
-- =============================================================================

SHOW TABLES IN SCHEMA NIFTY50_DB.RAW;

-- =============================================================================
-- 4. VERIFY EOD TABLE STRUCTURE
-- =============================================================================

DESC TABLE NIFTY50_DB.RAW.EOD_LANDING;

-- =============================================================================
-- 5. VERIFY COMPANY TABLE STRUCTURE
-- =============================================================================

DESC TABLE NIFTY50_DB.RAW.COMPANY_LANDING;

-- =============================================================================
-- 6. INITIAL ROW COUNT VALIDATION
-- =============================================================================

SELECT COUNT(*) AS EOD_LANDING_COUNT
FROM NIFTY50_DB.RAW.EOD_LANDING;

SELECT COUNT(*) AS COMPANY_LANDING_COUNT
FROM NIFTY50_DB.RAW.COMPANY_LANDING;

-- =============================================================================
-- END DDL 05
-- =============================================================================
