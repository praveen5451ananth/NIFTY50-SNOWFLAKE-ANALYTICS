USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;

-- =============================================================================
-- DDL 08 | ANALYTICS REPORTING TABLES
-- Small aggregate tables (tens of thousands of rows). They are refreshed with
-- INSERT OVERWRITE after each successful load: cheaper and safer than
-- incremental maintenance of cumulative/path-dependent metrics.
-- =============================================================================

CREATE TABLE IF NOT EXISTS ANALYTICS.SECTOR_DAILY_PERFORMANCE (
    TRADE_DATE              DATE           NOT NULL,
    TRADE_YEAR              NUMBER(4,0)    NOT NULL,
    SECTOR_CODE             VARCHAR(30)    NOT NULL,
    SECTOR_NAME             VARCHAR(100),
    ACTIVE_STOCKS           NUMBER(5,0),
    SECTOR_DAILY_RETURN     FLOAT,
    MARKET_EW_RETURN        FLOAT,
    EXCESS_RETURN           FLOAT,
    SECTOR_TURNOVER_INR     NUMBER(38,2),
    MARKET_TURNOVER_INR     NUMBER(38,2),
    TURNOVER_SHARE          FLOAT,
    WEIGHTED_CONTRIBUTION   FLOAT,
    CUMULATIVE_WEALTH_INDEX FLOAT,          -- 100 invested on the sectors first date
    BENCHMARK_WEALTH_INDEX  FLOAT,          -- 100 in the equal-weight NIFTY 50 basket
    DRAWDOWN                FLOAT,          -- wealth / running peak - 1
    REFRESHED_AT            TIMESTAMP_NTZ,
    CONSTRAINT PK_SECTOR_DAILY_PERFORMANCE PRIMARY KEY (TRADE_DATE, SECTOR_CODE)
) COMMENT = 'Daily sector performance with cumulative wealth index';

CREATE TABLE IF NOT EXISTS ANALYTICS.SECTOR_ANNUAL_PERFORMANCE (
    TRADE_YEAR                  NUMBER(4,0)    NOT NULL,
    SECTOR_CODE                 VARCHAR(30)    NOT NULL,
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
    REFRESHED_AT                TIMESTAMP_NTZ,
    CONSTRAINT PK_SECTOR_ANNUAL_PERFORMANCE PRIMARY KEY (TRADE_YEAR, SECTOR_CODE)
) COMMENT = 'Calendar-year sector performance';

CREATE TABLE IF NOT EXISTS ANALYTICS.SECTOR_ERA_PERFORMANCE (
    ERA_ID                      NUMBER(3,0)    NOT NULL,
    ERA_NAME                    VARCHAR(100),
    SECTOR_CODE                 VARCHAR(30)    NOT NULL,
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
    REFRESHED_AT                TIMESTAMP_NTZ,
    CONSTRAINT PK_SECTOR_ERA_PERFORMANCE PRIMARY KEY (ERA_ID, SECTOR_CODE)
) COMMENT = 'Sector performance by market era';

CREATE TABLE IF NOT EXISTS ANALYTICS.SECTOR_SCORECARD (
    SECTOR_CODE                 VARCHAR(30)    NOT NULL,
    SECTOR_NAME                 VARCHAR(100),
    START_DATE                  DATE,
    END_DATE                    DATE,
    TRADING_DAYS                NUMBER(6,0),
    ENDING_WEALTH_FROM_100      FLOAT,
    CAGR_PCT                    FLOAT,
    ANNUALIZED_VOLATILITY_PCT   FLOAT,
    SHARPE_RATIO                FLOAT,
    MAX_DRAWDOWN_PCT            FLOAT,
    BEST_DAY_PCT                FLOAT,
    WORST_DAY_PCT               FLOAT,
    AVG_TURNOVER_SHARE_PCT      FLOAT,
    CUMULATIVE_WEIGHTED_IMPACT_PCT FLOAT,
    REFRESHED_AT                TIMESTAMP_NTZ,
    CONSTRAINT PK_SECTOR_SCORECARD PRIMARY KEY (SECTOR_CODE)
) COMMENT = 'Full-history sector scorecard';

CREATE TABLE IF NOT EXISTS ANALYTICS.COMPANY_PERFORMANCE (
    SYMBOL                      VARCHAR(30)    NOT NULL,
    COMPANY_NAME                VARCHAR(200),
    CURRENT_SECTOR_CODE         VARCHAR(30),
    SECTOR_NAME                 VARCHAR(100),
    IS_CURRENT_INDEX_MEMBER     BOOLEAN,
    START_DATE                  DATE,
    END_DATE                    DATE,
    TRADING_DAYS                NUMBER(6,0),
    CUMULATIVE_RETURN_PCT       FLOAT,
    ENDING_WEALTH_FROM_100      FLOAT,
    CAGR_PCT                    FLOAT,
    ANNUALIZED_VOLATILITY_PCT   FLOAT,
    SHARPE_RATIO                FLOAT,
    MAX_DRAWDOWN_PCT            FLOAT,
    SHARE_OF_UNIVERSE_TURNOVER_PCT FLOAT,
    SECTOR_RETURN_RANK          NUMBER(4,0),
    OVERALL_RETURN_RANK         NUMBER(4,0),
    REFRESHED_AT                TIMESTAMP_NTZ,
    CONSTRAINT PK_COMPANY_PERFORMANCE PRIMARY KEY (SYMBOL)
) COMMENT = 'Per-company return and risk metrics (current sector shown)';
