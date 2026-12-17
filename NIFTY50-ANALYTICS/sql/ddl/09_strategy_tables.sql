
-- =============================================================================
-- FILE: 09_strategy_tables.sql
-- PROJECT: NIFTY50-SNOWFLAKE-ANALYTICS
-- PURPOSE: STRATEGY CONFIGURATION AND PORTFOLIO ANALYTICS
-- DATABASE: NIFTY50_DB
-- SCHEMA: STRATEGY
-- =============================================================================


-- =============================================================================
-- 0. ENVIRONMENT SETUP
-- =============================================================================

USE ROLE ACCOUNTADMIN;

USE WAREHOUSE NIFTY50_WH;

USE DATABASE NIFTY50_DB;

USE SCHEMA STRATEGY;


-- =============================================================================
-- 1. STRATEGY MASTER TABLE
-- =============================================================================

CREATE TABLE IF NOT EXISTS STRATEGY.DIM_STRATEGY
(
    STRATEGY_ID             NUMBER(10,0) NOT NULL,
    STRATEGY_CODE           VARCHAR(50) NOT NULL,
    STRATEGY_NAME           VARCHAR(200) NOT NULL,
    STRATEGY_DESCRIPTION    VARCHAR(1000),

    STRATEGY_TYPE           VARCHAR(50),
    BENCHMARK_SYMBOL        VARCHAR(50),

    INITIAL_CAPITAL         NUMBER(20,2),

    IS_ACTIVE               BOOLEAN DEFAULT TRUE,

    EFFECTIVE_FROM          DATE,
    EFFECTIVE_TO            DATE,

    CREATED_AT              TIMESTAMP_NTZ
                            DEFAULT CURRENT_TIMESTAMP(),

    UPDATED_AT              TIMESTAMP_NTZ
                            DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_DIM_STRATEGY
        PRIMARY KEY (STRATEGY_ID)
);


-- =============================================================================
-- 2. STRATEGY TARGET ALLOCATION TABLE
-- =============================================================================

CREATE TABLE IF NOT EXISTS STRATEGY.STRATEGY_TARGET_ALLOCATION
(
    STRATEGY_ID             NUMBER(10,0) NOT NULL,
    SYMBOL                  VARCHAR(50) NOT NULL,

    TARGET_WEIGHT           NUMBER(12,6) NOT NULL,
    MIN_WEIGHT              NUMBER(12,6),
    MAX_WEIGHT              NUMBER(12,6),

    EFFECTIVE_FROM          DATE NOT NULL,
    EFFECTIVE_TO            DATE,

    CREATED_AT              TIMESTAMP_NTZ
                            DEFAULT CURRENT_TIMESTAMP(),

    UPDATED_AT              TIMESTAMP_NTZ
                            DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_STRATEGY_TARGET_ALLOCATION
        PRIMARY KEY
        (
            STRATEGY_ID,
            SYMBOL,
            EFFECTIVE_FROM
        )
);


-- =============================================================================
-- 3. PORTFOLIO DAILY STAGING TABLE
-- =============================================================================

CREATE TRANSIENT TABLE IF NOT EXISTS STRATEGY.STG_PORTFOLIO_DAILY
(
    BATCH_ID                VARCHAR(100),

    STRATEGY_ID             NUMBER(10,0),
    TRADE_DATE              DATE,

    PORTFOLIO_VALUE         NUMBER(20,4),
    CASH_BALANCE            NUMBER(20,4),
    INVESTED_VALUE          NUMBER(20,4),

    DAILY_RETURN            NUMBER(18,8),
    CUMULATIVE_RETURN       NUMBER(18,8),
    BENCHMARK_RETURN        NUMBER(18,8),

    CREATED_AT              TIMESTAMP_NTZ
                            DEFAULT CURRENT_TIMESTAMP()
);


-- =============================================================================
-- 4. PORTFOLIO HOLDINGS DAILY STAGING TABLE
-- =============================================================================

CREATE TRANSIENT TABLE IF NOT EXISTS STRATEGY.STG_PORTFOLIO_HOLDING_DAILY
(
    BATCH_ID                VARCHAR(100),

    STRATEGY_ID             NUMBER(10,0),
    TRADE_DATE              DATE,

    SYMBOL                  VARCHAR(50),

    QUANTITY                NUMBER(20,6),
    PRICE                   NUMBER(20,4),
    MARKET_VALUE            NUMBER(20,4),

    PORTFOLIO_WEIGHT        NUMBER(12,6),
    TARGET_WEIGHT           NUMBER(12,6),
    WEIGHT_DRIFT            NUMBER(12,6),

    CREATED_AT              TIMESTAMP_NTZ
                            DEFAULT CURRENT_TIMESTAMP()
);


-- =============================================================================
-- 5. REBALANCE EVENT STAGING TABLE
-- =============================================================================

CREATE TRANSIENT TABLE IF NOT EXISTS STRATEGY.STG_REBALANCE_EVENT
(
    BATCH_ID                VARCHAR(100),

    STRATEGY_ID             NUMBER(10,0),
    TRADE_DATE              DATE,

    SYMBOL                  VARCHAR(50),

    ACTION                  VARCHAR(20),

    CURRENT_QUANTITY        NUMBER(20,6),
    TARGET_QUANTITY         NUMBER(20,6),
    QUANTITY_CHANGE         NUMBER(20,6),

    EXECUTION_PRICE         NUMBER(20,4),
    ESTIMATED_VALUE         NUMBER(20,4),

    REASON                  VARCHAR(500),

    CREATED_AT              TIMESTAMP_NTZ
                            DEFAULT CURRENT_TIMESTAMP()
);


-- =============================================================================
-- 6. PORTFOLIO DAILY FACT TABLE
-- =============================================================================

CREATE TABLE IF NOT EXISTS STRATEGY.FACT_PORTFOLIO_DAILY
(
    STRATEGY_ID             NUMBER(10,0) NOT NULL,
    TRADE_DATE              DATE NOT NULL,

    PORTFOLIO_VALUE         NUMBER(20,4),
    CASH_BALANCE            NUMBER(20,4),
    INVESTED_VALUE          NUMBER(20,4),

    DAILY_RETURN            NUMBER(18,8),
    CUMULATIVE_RETURN       NUMBER(18,8),
    BENCHMARK_RETURN        NUMBER(18,8),

    BATCH_ID                VARCHAR(100),

    CREATED_AT              TIMESTAMP_NTZ
                            DEFAULT CURRENT_TIMESTAMP(),

    UPDATED_AT              TIMESTAMP_NTZ
                            DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_FACT_PORTFOLIO_DAILY
        PRIMARY KEY
        (
            STRATEGY_ID,
            TRADE_DATE
        )
);


-- =============================================================================
-- 7. PORTFOLIO HOLDINGS DAILY FACT TABLE
-- =============================================================================

CREATE TABLE IF NOT EXISTS STRATEGY.FACT_PORTFOLIO_HOLDING_DAILY
(
    STRATEGY_ID             NUMBER(10,0) NOT NULL,
    TRADE_DATE              DATE NOT NULL,
    SYMBOL                  VARCHAR(50) NOT NULL,

    QUANTITY                NUMBER(20,6),
    PRICE                   NUMBER(20,4),
    MARKET_VALUE            NUMBER(20,4),

    PORTFOLIO_WEIGHT        NUMBER(12,6),
    TARGET_WEIGHT           NUMBER(12,6),
    WEIGHT_DRIFT            NUMBER(12,6),

    BATCH_ID                VARCHAR(100),

    CREATED_AT              TIMESTAMP_NTZ
                            DEFAULT CURRENT_TIMESTAMP(),

    UPDATED_AT              TIMESTAMP_NTZ
                            DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_FACT_PORTFOLIO_HOLDING_DAILY
        PRIMARY KEY
        (
            STRATEGY_ID,
            TRADE_DATE,
            SYMBOL
        )
);


-- =============================================================================
-- 8. REBALANCE EVENT FACT TABLE
-- =============================================================================

CREATE TABLE IF NOT EXISTS STRATEGY.FACT_REBALANCE_EVENT
(
    REBALANCE_EVENT_ID      NUMBER(38,0)
                            AUTOINCREMENT START 1 INCREMENT 1,

    STRATEGY_ID             NUMBER(10,0) NOT NULL,
    TRADE_DATE              DATE NOT NULL,

    SYMBOL                  VARCHAR(50) NOT NULL,

    ACTION                  VARCHAR(20),

    CURRENT_QUANTITY        NUMBER(20,6),
    TARGET_QUANTITY         NUMBER(20,6),
    QUANTITY_CHANGE         NUMBER(20,6),

    EXECUTION_PRICE         NUMBER(20,4),
    ESTIMATED_VALUE         NUMBER(20,4),

    REASON                  VARCHAR(500),

    BATCH_ID                VARCHAR(100),

    CREATED_AT              TIMESTAMP_NTZ
                            DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_FACT_REBALANCE_EVENT
        PRIMARY KEY (REBALANCE_EVENT_ID)
);


-- =============================================================================
-- 9. STRATEGY SCORECARD TABLE
-- =============================================================================

CREATE TABLE IF NOT EXISTS STRATEGY.STRATEGY_SCORECARD
(
    STRATEGY_ID             NUMBER(10,0) NOT NULL,
    AS_OF_DATE              DATE NOT NULL,

    TOTAL_RETURN            NUMBER(18,8),
    ANNUALIZED_RETURN       NUMBER(18,8),

    VOLATILITY              NUMBER(18,8),
    SHARPE_RATIO            NUMBER(18,8),
    SORTINO_RATIO           NUMBER(18,8),

    MAX_DRAWDOWN            NUMBER(18,8),

    WINNING_DAYS            NUMBER(10,0),
    LOSING_DAYS             NUMBER(10,0),

    TOTAL_TRADES            NUMBER(10,0),

    BENCHMARK_RETURN        NUMBER(18,8),
    EXCESS_RETURN           NUMBER(18,8),

    BATCH_ID                VARCHAR(100),

    CREATED_AT              TIMESTAMP_NTZ
                            DEFAULT CURRENT_TIMESTAMP(),

    UPDATED_AT              TIMESTAMP_NTZ
                            DEFAULT CURRENT_TIMESTAMP(),

    CONSTRAINT PK_STRATEGY_SCORECARD
        PRIMARY KEY
        (
            STRATEGY_ID,
            AS_OF_DATE
        )
);


-- =============================================================================
-- 10. VALIDATE STRATEGY TABLES
-- =============================================================================

SHOW TABLES IN SCHEMA NIFTY50_DB.STRATEGY;


-- =============================================================================
-- 11. DISPLAY TABLE DETAILS
-- =============================================================================

SELECT
    TABLE_CATALOG,
    TABLE_SCHEMA,
    TABLE_NAME,
    TABLE_TYPE,
    ROW_COUNT,
    CREATED
FROM NIFTY50_DB.INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'STRATEGY'
ORDER BY TABLE_NAME;


-- =============================================================================
-- 12. VERIFY EXPECTED TABLE COUNT
-- =============================================================================

SELECT
    COUNT(*) AS TOTAL_STRATEGY_TABLES
FROM NIFTY50_DB.INFORMATION_SCHEMA.TABLES
WHERE TABLE_SCHEMA = 'STRATEGY'
AND TABLE_NAME IN
(
    'DIM_STRATEGY',
    'STRATEGY_TARGET_ALLOCATION',
    'STG_PORTFOLIO_DAILY',
    'STG_PORTFOLIO_HOLDING_DAILY',
    'STG_REBALANCE_EVENT',
    'FACT_PORTFOLIO_DAILY',
    'FACT_PORTFOLIO_HOLDING_DAILY',
    'FACT_REBALANCE_EVENT',
    'STRATEGY_SCORECARD'
);


-- =============================================================================
-- END OF FILE 09
-- =============================================================================
