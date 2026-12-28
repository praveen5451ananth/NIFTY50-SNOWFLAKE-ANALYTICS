
-- =============================================================================
-- FILE: 06_dimension_tables.sql
-- PROJECT: NIFTY50 STOCK MARKET ANALYTICS
-- LAYER: CLEAN
-- PURPOSE:
--   1. Create reference tables
--   2. Create calendar and market-era dimensions
--   3. Create company dimension with Hybrid SCD Type 1 + Type 2
--   4. Create company staging and change-set tables
-- =============================================================================


-- =============================================================================
-- 00. EXECUTION CONTEXT
-- =============================================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;
USE SCHEMA CLEAN;


-- =============================================================================
-- 01. SYMBOL ALIAS REFERENCE
-- Historical NSE symbol -> current canonical symbol
-- =============================================================================

CREATE TABLE IF NOT EXISTS CLEAN.SYMBOL_ALIAS (
    OLD_SYMBOL          VARCHAR(30) NOT NULL,
    NEW_SYMBOL          VARCHAR(30) NOT NULL,
    NOTE                VARCHAR(200),
    UPDATED_AT          TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_SYMBOL_ALIAS
        PRIMARY KEY (OLD_SYMBOL)
)
COMMENT = 'Historical NSE symbol to current canonical symbol mapping';


-- =============================================================================
-- 02. INDUSTRY TO SECTOR MAPPING
-- =============================================================================

CREATE TABLE IF NOT EXISTS CLEAN.INDUSTRY_SECTOR_MAP (
    INDUSTRY_KEY        VARCHAR(100) NOT NULL,
    NSE_INDUSTRY        VARCHAR(100) NOT NULL,
    SECTOR_CODE         VARCHAR(30) NOT NULL,
    UPDATED_AT          TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_INDUSTRY_SECTOR_MAP
        PRIMARY KEY (INDUSTRY_KEY)
)
COMMENT = 'Maps NSE industry classification to project analysis sectors';


-- =============================================================================
-- 03. SECTOR DIMENSION
-- SCD TYPE 1
-- =============================================================================

CREATE TABLE IF NOT EXISTS CLEAN.DIM_SECTOR (
    SECTOR_CODE         VARCHAR(30) NOT NULL,
    SECTOR_NAME         VARCHAR(100) NOT NULL,
    SECTOR_DESCRIPTION  VARCHAR(500),
    CREATED_AT          TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    UPDATED_AT          TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_DIM_SECTOR
        PRIMARY KEY (SECTOR_CODE)
)
COMMENT = 'Sector dimension - SCD Type 1';


-- =============================================================================
-- 04. DATE DIMENSION
-- Indian financial year: April to March
-- FISCAL_YEAR represents the ending year.
-- Example: April 2024 to March 2025 = FY 2025
-- =============================================================================

CREATE TABLE IF NOT EXISTS CLEAN.DIM_DATE (
    DATE_KEY            NUMBER(8,0) NOT NULL,
    CALENDAR_DATE       DATE NOT NULL,

    YEAR                NUMBER(4,0) NOT NULL,
    QUARTER             NUMBER(1,0) NOT NULL,

    MONTH               NUMBER(2,0) NOT NULL,
    MONTH_NAME          VARCHAR(10) NOT NULL,

    DAY_OF_MONTH        NUMBER(2,0) NOT NULL,
    DAY_OF_WEEK_ISO     NUMBER(1,0) NOT NULL,
    DAY_NAME            VARCHAR(10) NOT NULL,

    WEEK_OF_YEAR_ISO    NUMBER(2,0) NOT NULL,
    IS_WEEKEND          BOOLEAN NOT NULL,

    FISCAL_YEAR         NUMBER(4,0) NOT NULL,
    FISCAL_QUARTER      NUMBER(1,0) NOT NULL,

    MONTH_START_DATE    DATE NOT NULL,
    QUARTER_START_DATE  DATE NOT NULL,

    CONSTRAINT PK_DIM_DATE
        PRIMARY KEY (DATE_KEY)
)
COMMENT = 'Calendar dimension with Indian financial year attributes';


-- =============================================================================
-- 05. MARKET ERA DIMENSION
-- =============================================================================

CREATE TABLE IF NOT EXISTS CLEAN.DIM_MARKET_ERA (
    ERA_ID              NUMBER(3,0) NOT NULL,
    ERA_NAME            VARCHAR(100) NOT NULL,
    START_DATE          DATE NOT NULL,
    END_DATE            DATE NOT NULL,
    UPDATED_AT          TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_DIM_MARKET_ERA
        PRIMARY KEY (ERA_ID)
)
COMMENT = 'Market regime definitions for historical market analysis';


-- =============================================================================
-- 06. COMPANY SURROGATE KEY SEQUENCE
-- =============================================================================

CREATE SEQUENCE IF NOT EXISTS CLEAN.SEQ_COMPANY_SK
    START = 1
    INCREMENT = 1;


-- =============================================================================
-- 07. COMPANY DIMENSION
-- HYBRID SCD TYPE 1 + TYPE 2
--
-- TYPE 2 ATTRIBUTES:
--   SECTOR_CODE
--   IS_INDEX_MEMBER
--
-- TYPE 1 ATTRIBUTES:
--   COMPANY_NAME
--   ISIN
--   NSE_INDUSTRY
--
-- BUSINESS KEY:
--   SYMBOL
--
-- SURROGATE KEY:
--   COMPANY_SK
--
-- CURRENT RECORD:
--   IS_CURRENT = TRUE
-- =============================================================================

CREATE TABLE IF NOT EXISTS CLEAN.DIM_COMPANY (
    COMPANY_SK          NUMBER(38,0)
                        NOT NULL
                        DEFAULT CLEAN.SEQ_COMPANY_SK.NEXTVAL,

    SYMBOL              VARCHAR(30) NOT NULL,
    COMPANY_NAME        VARCHAR(200),
    ISIN                VARCHAR(12),
    NSE_INDUSTRY        VARCHAR(100),

    SECTOR_CODE         VARCHAR(30) NOT NULL,
    IS_INDEX_MEMBER     BOOLEAN NOT NULL,

    EFFECTIVE_FROM      DATE NOT NULL,
    EFFECTIVE_TO        DATE NOT NULL,

    IS_CURRENT          BOOLEAN NOT NULL,
    VERSION_NUMBER      NUMBER(5,0) NOT NULL,

    SCD2_HASH           VARCHAR(64) NOT NULL,

    SOURCE_SYSTEM       VARCHAR(50),
    FIRST_BATCH_ID      VARCHAR(60),
    LAST_BATCH_ID       VARCHAR(60),

    CREATED_AT          TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    UPDATED_AT          TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_DIM_COMPANY
        PRIMARY KEY (COMPANY_SK),

    CONSTRAINT UK_DIM_COMPANY_VERSION
        UNIQUE (SYMBOL, EFFECTIVE_FROM),

    CONSTRAINT FK_DIM_COMPANY_SECTOR
        FOREIGN KEY (SECTOR_CODE)
        REFERENCES CLEAN.DIM_SECTOR (SECTOR_CODE)
)
DATA_RETENTION_TIME_IN_DAYS = 7
COMMENT = 'Company dimension using Hybrid SCD Type 1 and Type 2';


-- =============================================================================
-- 08. COMPANY STAGING TABLE
-- Transient staging table for validated company snapshots
-- MERGED_AT IS NULL means not yet processed into DIM_COMPANY.
-- =============================================================================

CREATE TRANSIENT TABLE IF NOT EXISTS CLEAN.STG_COMPANY (
    BATCH_ID            VARCHAR(60),
    SNAPSHOT_DATE       DATE,
    SNAPSHOT_TYPE       VARCHAR(30),

    SYMBOL              VARCHAR(30),
    SOURCE_SYMBOL       VARCHAR(30),

    COMPANY_NAME        VARCHAR(200),
    ISIN                VARCHAR(12),
    NSE_INDUSTRY        VARCHAR(100),
    SECTOR_CODE         VARCHAR(30),

    IS_INDEX_MEMBER     BOOLEAN,

    REJECT_REASON       VARCHAR(500),

    SOURCE_SYSTEM       VARCHAR(50),
    SOURCE_FILE         VARCHAR(500),

    FILE_ROW_NUMBER     NUMBER(18,0),
    FILE_REGISTERED_AT  TIMESTAMP_NTZ,

    STAGED_AT           TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP(),
    MERGED_AT           TIMESTAMP_NTZ
)
COMMENT = 'Typed and validated company snapshot rows awaiting SCD processing';


-- =============================================================================
-- 09. COMPANY CHANGESET STAGING TABLE
-- Stores differences between incoming company snapshots and current dimension
-- =============================================================================

CREATE TRANSIENT TABLE IF NOT EXISTS CLEAN.STG_COMPANY_CHANGESET (
    BATCH_ID                VARCHAR(60),
    SNAPSHOT_DATE           DATE,
    SNAPSHOT_TYPE           VARCHAR(30),

    SYMBOL                  VARCHAR(30),

    NEW_COMPANY_NAME        VARCHAR(200),
    NEW_ISIN                VARCHAR(12),
    NEW_NSE_INDUSTRY        VARCHAR(100),
    NEW_SECTOR_CODE         VARCHAR(30),
    NEW_IS_INDEX_MEMBER     BOOLEAN,

    NEW_SCD2_HASH           VARCHAR(64),

    CURRENT_SK              NUMBER(38,0),
    CURRENT_VERSION         NUMBER(5,0),
    CURRENT_EFFECTIVE_FROM  DATE,

    OLD_SCD2_HASH           VARCHAR(64),

    TYPE1_DIFF              BOOLEAN,

    SCD_ACTION              VARCHAR(30),

    SOURCE_SYSTEM           VARCHAR(50)
)
COMMENT = 'SCD change set for company snapshots';


-- =============================================================================
-- 10. TABLE AND SEQUENCE VALIDATION
-- =============================================================================

SHOW TABLES IN SCHEMA NIFTY50_DB.CLEAN;

SHOW SEQUENCES IN SCHEMA NIFTY50_DB.CLEAN;


-- =============================================================================
-- END OF FILE
-- =============================================================================


SELECT TABLE_NAME
FROM NIFTY50_DB.INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'CLEAN'
ORDER BY TABLE_NAME;