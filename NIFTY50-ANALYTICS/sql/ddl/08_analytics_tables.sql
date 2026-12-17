
-- =============================================================================
-- FILE: 08_analytics_tables.sql
-- PROJECT: NIFTY50 STOCK MARKET ANALYTICS
-- LAYER: ANALYTICS
-- PURPOSE:
--   1. Sector daily performance
--   2. Sector annual performance
--   3. Sector market-era performance
--   4. Sector scorecard
--   5. Company performance
-- =============================================================================


-- =============================================================================
-- 00. EXECUTION CONTEXT
-- =============================================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;
USE SCHEMA ANALYTICS;


-- =============================================================================
-- 01. SECTOR DAILY PERFORMANCE
--
-- Grain:
--   One row per TRADE_DATE x SECTOR_CODE.
--
-- Includes:
--   Daily return, excess return, cumulative wealth,
--   benchmark wealth and drawdown.
-- =============================================================================

CREATE TABLE IF NOT EXISTS ANALYTICS.SECTOR_DAILY_PERFORMANCE (

    TRADE_DATE                  DATE NOT NULL,

    TRADE_YEAR                  NUMBER(4,0) NOT NULL,

    SECTOR_CODE                 VARCHAR(30) NOT NULL,

    SECTOR_NAME                 VARCHAR(100),

    ACTIVE_STOCKS               NUMBER(5,0),

    SECTOR_DAILY_RETURN         FLOAT,

    MARKET_EW_RETURN            FLOAT,

    EXCESS_RETURN               FLOAT,

    SECTOR_TURNOVER_INR         NUMBER(38,2),

    MARKET_TURNOVER_INR         NUMBER(38,2),

    TURNOVER_SHARE              FLOAT,

    WEIGHTED_CONTRIBUTION       FLOAT,

    CUMULATIVE_WEALTH_INDEX     FLOAT,

    BENCHMARK_WEALTH_INDEX      FLOAT,

    DRAWDOWN                    FLOAT,

    REFRESHED_AT                TIMESTAMP_NTZ
                                DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_SECTOR_DAILY_PERFORMANCE
        PRIMARY KEY (TRADE_DATE, SECTOR_CODE)

)
COMMENT = 'Daily sector performance with cumulative wealth index';


-- =============================================================================
-- 02. SECTOR ANNUAL PERFORMANCE
--
-- Grain:
--   One row per TRADE_YEAR x SECTOR_CODE.
-- =============================================================================

CREATE TABLE IF NOT EXISTS ANALYTICS.SECTOR_ANNUAL_PERFORMANCE (

    TRADE_YEAR                  NUMBER(4,0) NOT NULL,

    SECTOR_CODE                 VARCHAR(30) NOT NULL,

    SECTOR_NAME                 VARCHAR(100),

    TRADING_DAYS                NUMBER(5,0),

    ANNUAL_RETURN_PCT           FLOAT,

    BENCHMARK_RETURN_PCT        FLOAT,

    EXCESS_RETURN_PCT           FLOAT,

    ANNUAL_VOLATILITY_PCT       FLOAT,

    AVG_TURNOVER_SHARE_PCT      FLOAT,

    WEIGHTED_CONTRIBUTION_PCT   FLOAT,

    WORST_DRAWDOWN_PCT          FLOAT,

    RETURN_RANK_IN_YEAR         NUMBER(3,0),

    REFRESHED_AT                TIMESTAMP_NTZ
                                DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_SECTOR_ANNUAL_PERFORMANCE
        PRIMARY KEY (TRADE_YEAR, SECTOR_CODE)

)
COMMENT = 'Calendar-year sector performance';


-- =============================================================================
-- 03. SECTOR ERA PERFORMANCE
--
-- Grain:
--   One row per ERA_ID x SECTOR_CODE.
--
-- Market regimes are defined in CLEAN.DIM_MARKET_ERA.
-- =============================================================================

CREATE TABLE IF NOT EXISTS ANALYTICS.SECTOR_ERA_PERFORMANCE (

    ERA_ID                      NUMBER(3,0) NOT NULL,

    ERA_NAME                    VARCHAR(100),

    SECTOR_CODE                 VARCHAR(30) NOT NULL,

    SECTOR_NAME                 VARCHAR(100),

    FIRST_DATE                  DATE,

    LAST_DATE                   DATE,

    TRADING_DAYS                NUMBER(6,0),

    CUMULATIVE_RETURN_PCT       FLOAT,

    CAGR_PCT                    FLOAT,

    BENCHMARK_RETURN_PCT        FLOAT,

    ANNUAL_VOLATILITY_PCT       FLOAT,

    AVG_TURNOVER_SHARE_PCT      FLOAT,

    WEIGHTED_IMPACT_PCT         FLOAT,

    REFRESHED_AT                TIMESTAMP_NTZ
                                DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_SECTOR_ERA_PERFORMANCE
        PRIMARY KEY (ERA_ID, SECTOR_CODE)

)
COMMENT = 'Sector performance by market era';


-- =============================================================================
-- 04. SECTOR SCORECARD
--
-- Grain:
--   One row per SECTOR_CODE.
--
-- Full-history risk and return metrics.
-- =============================================================================

CREATE TABLE IF NOT EXISTS ANALYTICS.SECTOR_SCORECARD (

    SECTOR_CODE                     VARCHAR(30) NOT NULL,

    SECTOR_NAME                     VARCHAR(100),

    START_DATE                      DATE,

    END_DATE                        DATE,

    TRADING_DAYS                    NUMBER(6,0),

    ENDING_WEALTH_FROM_100          FLOAT,

    CAGR_PCT                        FLOAT,

    ANNUALIZED_VOLATILITY_PCT       FLOAT,

    SHARPE_RATIO                    FLOAT,

    MAX_DRAWDOWN_PCT                FLOAT,

    BEST_DAY_PCT                    FLOAT,

    WORST_DAY_PCT                   FLOAT,

    AVG_TURNOVER_SHARE_PCT          FLOAT,

    CUMULATIVE_WEIGHTED_IMPACT_PCT  FLOAT,

    REFRESHED_AT                    TIMESTAMP_NTZ
                                    DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_SECTOR_SCORECARD
        PRIMARY KEY (SECTOR_CODE)

)
COMMENT = 'Full-history sector return and risk scorecard';


-- =============================================================================
-- 05. COMPANY PERFORMANCE
--
-- Grain:
--   One row per SYMBOL.
--
-- Current sector is shown alongside full-history performance.
-- =============================================================================

CREATE TABLE IF NOT EXISTS ANALYTICS.COMPANY_PERFORMANCE (

    SYMBOL                          VARCHAR(30) NOT NULL,

    COMPANY_NAME                    VARCHAR(200),

    CURRENT_SECTOR_CODE             VARCHAR(30),

    SECTOR_NAME                     VARCHAR(100),

    IS_CURRENT_INDEX_MEMBER         BOOLEAN,

    START_DATE                      DATE,

    END_DATE                        DATE,

    TRADING_DAYS                    NUMBER(6,0),

    CUMULATIVE_RETURN_PCT           FLOAT,

    ENDING_WEALTH_FROM_100          FLOAT,

    CAGR_PCT                        FLOAT,

    ANNUALIZED_VOLATILITY_PCT       FLOAT,

    SHARPE_RATIO                    FLOAT,

    MAX_DRAWDOWN_PCT                FLOAT,

    SHARE_OF_UNIVERSE_TURNOVER_PCT  FLOAT,

    SECTOR_RETURN_RANK              NUMBER(4,0),

    OVERALL_RETURN_RANK             NUMBER(4,0),

    REFRESHED_AT                    TIMESTAMP_NTZ
                                    DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_COMPANY_PERFORMANCE
        PRIMARY KEY (SYMBOL)

)
COMMENT = 'Per-company return and risk metrics';


-- =============================================================================
-- 06. VALIDATION
-- =============================================================================

SHOW TABLES IN SCHEMA NIFTY50_DB.ANALYTICS;


-- =============================================================================
-- END OF FILE
-- =============================================================================


SELECT TABLE_SCHEMA, TABLE_NAME
FROM NIFTY50_DB.INFORMATION_SCHEMA.TABLES
WHERE
    (TABLE_SCHEMA = 'CLEAN'
     AND TABLE_NAME IN (
         'STG_EOD',
         'STG_EOD_CHANGESET',
         'STG_AFFECTED_DATES',
         'FACT_STOCK_DAILY',
         'FACT_SECTOR_DAILY'
     ))
    OR
    (TABLE_SCHEMA = 'ANALYTICS'
     AND TABLE_NAME IN (
         'SECTOR_DAILY_PERFORMANCE',
         'SECTOR_ANNUAL_PERFORMANCE',
         'SECTOR_ERA_PERFORMANCE',
         'SECTOR_SCORECARD',
         'COMPANY_PERFORMANCE'
     ))
ORDER BY TABLE_SCHEMA, TABLE_NAME;