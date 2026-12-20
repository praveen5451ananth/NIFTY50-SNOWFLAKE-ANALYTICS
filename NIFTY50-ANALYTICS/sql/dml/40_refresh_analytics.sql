USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;

SET TRADING_DAYS = 252;
SET RISK_FREE_RATE = 0.06;

EXECUTE IMMEDIATE $$
BEGIN

BEGIN TRANSACTION;

-- =========================================================
-- 1. DAILY SECTOR PERFORMANCE
-- =========================================================

INSERT OVERWRITE INTO ANALYTICS.SECTOR_DAILY_PERFORMANCE (
    TRADE_DATE,
    TRADE_YEAR,
    SECTOR_CODE,
    SECTOR_NAME,
    ACTIVE_STOCKS,
    SECTOR_DAILY_RETURN,
    MARKET_EW_RETURN,
    EXCESS_RETURN,
    SECTOR_TURNOVER_INR,
    MARKET_TURNOVER_INR,
    TURNOVER_SHARE,
    WEIGHTED_CONTRIBUTION,
    CUMULATIVE_WEALTH_INDEX,
    BENCHMARK_WEALTH_INDEX,
    DRAWDOWN,
    REFRESHED_AT
)

WITH base AS (

    SELECT
        f.TRADE_DATE,
        YEAR(f.TRADE_DATE) AS TRADE_YEAR,
        f.SECTOR_CODE,
        s.SECTOR_NAME,
        f.ACTIVE_STOCKS,
        f.SECTOR_EW_RETURN,
        f.MARKET_EW_RETURN,

        f.SECTOR_EW_RETURN - f.MARKET_EW_RETURN
            AS EXCESS_RETURN,

        f.SECTOR_TURNOVER_INR,
        f.MARKET_TURNOVER_INR,
        f.TURNOVER_SHARE,
        f.WEIGHTED_CONTRIBUTION,

        100 * EXP(
            SUM(LN(1 + f.SECTOR_EW_RETURN)) OVER (
                PARTITION BY f.SECTOR_CODE
                ORDER BY f.TRADE_DATE
                ROWS BETWEEN UNBOUNDED PRECEDING
                AND CURRENT ROW
            )
        ) AS CUMULATIVE_WEALTH_INDEX,

        100 * EXP(
            SUM(LN(1 + f.MARKET_EW_RETURN)) OVER (
                PARTITION BY f.SECTOR_CODE
                ORDER BY f.TRADE_DATE
                ROWS BETWEEN UNBOUNDED PRECEDING
                AND CURRENT ROW
            )
        ) AS BENCHMARK_WEALTH_INDEX

    FROM CLEAN.FACT_SECTOR_DAILY f

    LEFT JOIN CLEAN.DIM_SECTOR s
        ON s.SECTOR_CODE = f.SECTOR_CODE

    WHERE f.SECTOR_EW_RETURN > -1
      AND f.MARKET_EW_RETURN > -1

)

SELECT
    b.*,

    b.CUMULATIVE_WEALTH_INDEX /
        NULLIF(
            MAX(b.CUMULATIVE_WEALTH_INDEX) OVER (
                PARTITION BY b.SECTOR_CODE
                ORDER BY b.TRADE_DATE
                ROWS BETWEEN UNBOUNDED PRECEDING
                AND CURRENT ROW
            ), 0
        ) - 1 AS DRAWDOWN,

    CURRENT_TIMESTAMP() AS REFRESHED_AT

FROM base b;


-- =========================================================
-- 2. ANNUAL SECTOR PERFORMANCE
-- =========================================================

INSERT OVERWRITE INTO ANALYTICS.SECTOR_ANNUAL_PERFORMANCE (
    TRADE_YEAR,
    SECTOR_CODE,
    SECTOR_NAME,
    TRADING_DAYS,
    ANNUAL_RETURN_PCT,
    BENCHMARK_RETURN_PCT,
    EXCESS_RETURN_PCT,
    ANNUAL_VOLATILITY_PCT,
    AVG_TURNOVER_SHARE_PCT,
    WEIGHTED_CONTRIBUTION_PCT,
    WORST_DRAWDOWN_PCT,
    RETURN_RANK_IN_YEAR,
    REFRESHED_AT
)

WITH yearly AS (

    SELECT
        TRADE_YEAR,
        SECTOR_CODE,
        MAX(SECTOR_NAME) AS SECTOR_NAME,

        COUNT(*) AS TRADING_DAYS,

        (
            EXP(SUM(LN(1 + SECTOR_DAILY_RETURN))) - 1
        ) * 100 AS ANNUAL_RETURN_PCT,

        (
            EXP(SUM(LN(1 + MARKET_EW_RETURN))) - 1
        ) * 100 AS BENCHMARK_RETURN_PCT,

        STDDEV(SECTOR_DAILY_RETURN)
            * SQRT($TRADING_DAYS)
            * 100 AS ANNUAL_VOLATILITY_PCT,

        AVG(TURNOVER_SHARE)
            * 100 AS AVG_TURNOVER_SHARE_PCT,

        SUM(WEIGHTED_CONTRIBUTION)
            * 100 AS WEIGHTED_CONTRIBUTION_PCT,

        MIN(DRAWDOWN)
            * 100 AS WORST_DRAWDOWN_PCT

    FROM ANALYTICS.SECTOR_DAILY_PERFORMANCE

    GROUP BY
        TRADE_YEAR,
        SECTOR_CODE

)

SELECT
    TRADE_YEAR,
    SECTOR_CODE,
    SECTOR_NAME,
    TRADING_DAYS,

    ROUND(ANNUAL_RETURN_PCT, 2),

    ROUND(BENCHMARK_RETURN_PCT, 2),

    ROUND(
        ANNUAL_RETURN_PCT - BENCHMARK_RETURN_PCT,
        2
    ),

    ROUND(ANNUAL_VOLATILITY_PCT, 2),

    ROUND(AVG_TURNOVER_SHARE_PCT, 2),

    ROUND(WEIGHTED_CONTRIBUTION_PCT, 2),

    ROUND(WORST_DRAWDOWN_PCT, 2),

    RANK() OVER (
        PARTITION BY TRADE_YEAR
        ORDER BY ANNUAL_RETURN_PCT DESC
    ),

    CURRENT_TIMESTAMP()

FROM yearly;


-- =========================================================
-- 3. MARKET ERA PERFORMANCE
-- =========================================================

INSERT OVERWRITE INTO ANALYTICS.SECTOR_ERA_PERFORMANCE (
    ERA_ID,
    ERA_NAME,
    SECTOR_CODE,
    SECTOR_NAME,
    FIRST_DATE,
    LAST_DATE,
    TRADING_DAYS,
    CUMULATIVE_RETURN_PCT,
    CAGR_PCT,
    BENCHMARK_RETURN_PCT,
    ANNUAL_VOLATILITY_PCT,
    AVG_TURNOVER_SHARE_PCT,
    WEIGHTED_IMPACT_PCT,
    REFRESHED_AT
)

SELECT

    e.ERA_ID,
    e.ERA_NAME,
    p.SECTOR_CODE,

    MAX(p.SECTOR_NAME),

    MIN(p.TRADE_DATE),

    MAX(p.TRADE_DATE),

    COUNT(*),

    ROUND(
        (
            EXP(SUM(LN(1 + p.SECTOR_DAILY_RETURN))) - 1
        ) * 100,
        2
    ),

    ROUND(
        (
            POWER(
                EXP(SUM(LN(1 + p.SECTOR_DAILY_RETURN))),
                365.25 / NULLIF(
                    DATEDIFF(
                        day,
                        MIN(p.TRADE_DATE),
                        MAX(p.TRADE_DATE)
                    ),
                    0
                )
            ) - 1
        ) * 100,
        2
    ),

    ROUND(
        (
            EXP(SUM(LN(1 + p.MARKET_EW_RETURN))) - 1
        ) * 100,
        2
    ),

    ROUND(
        STDDEV(p.SECTOR_DAILY_RETURN)
            * SQRT($TRADING_DAYS)
            * 100,
        2
    ),

    ROUND(
        AVG(p.TURNOVER_SHARE) * 100,
        2
    ),

    ROUND(
        SUM(p.WEIGHTED_CONTRIBUTION) * 100,
        2
    ),

    CURRENT_TIMESTAMP()

FROM ANALYTICS.SECTOR_DAILY_PERFORMANCE p

JOIN CLEAN.DIM_MARKET_ERA e

    ON p.TRADE_DATE BETWEEN
       e.START_DATE AND e.END_DATE

GROUP BY
    e.ERA_ID,
    e.ERA_NAME,
    p.SECTOR_CODE;


-- =========================================================
-- 4. SECTOR SCORECARD
-- =========================================================

INSERT OVERWRITE INTO ANALYTICS.SECTOR_SCORECARD (
    SECTOR_CODE,
    SECTOR_NAME,
    START_DATE,
    END_DATE,
    TRADING_DAYS,
    ENDING_WEALTH_FROM_100,
    CAGR_PCT,
    ANNUALIZED_VOLATILITY_PCT,
    SHARPE_RATIO,
    MAX_DRAWDOWN_PCT,
    BEST_DAY_PCT,
    WORST_DAY_PCT,
    AVG_TURNOVER_SHARE_PCT,
    CUMULATIVE_WEIGHTED_IMPACT_PCT,
    REFRESHED_AT
)

WITH stats AS (

    SELECT
        SECTOR_CODE,

        MAX(SECTOR_NAME) AS SECTOR_NAME,

        MIN(TRADE_DATE) AS START_DATE,

        MAX(TRADE_DATE) AS END_DATE,

        COUNT(*) AS TRADING_DAYS,

        EXP(
            SUM(LN(1 + SECTOR_DAILY_RETURN))
        ) AS GROWTH,

        STDDEV(SECTOR_DAILY_RETURN)
            * SQRT($TRADING_DAYS) AS VOL,

        MIN(DRAWDOWN) AS MAX_DD,

        MAX(SECTOR_DAILY_RETURN) AS BEST_DAY,

        MIN(SECTOR_DAILY_RETURN) AS WORST_DAY,

        AVG(TURNOVER_SHARE) AS AVG_SHARE,

        SUM(WEIGHTED_CONTRIBUTION) AS IMPACT

    FROM ANALYTICS.SECTOR_DAILY_PERFORMANCE

    GROUP BY SECTOR_CODE

),

with_cagr AS (

    SELECT
        s.*,

        POWER(
            s.GROWTH,
            365.25 / NULLIF(
                DATEDIFF(
                    day,
                    s.START_DATE,
                    s.END_DATE
                ),
                0
            )
        ) - 1 AS CAGR

    FROM stats s

)

SELECT
    SECTOR_CODE,
    SECTOR_NAME,
    START_DATE,
    END_DATE,
    TRADING_DAYS,

    ROUND(100 * GROWTH, 2),

    ROUND(CAGR * 100, 2),

    ROUND(VOL * 100, 2),

    ROUND(
        (CAGR - $RISK_FREE_RATE)
        / NULLIF(VOL, 0),
        2
    ),

    ROUND(MAX_DD * 100, 2),

    ROUND(BEST_DAY * 100, 2),

    ROUND(WORST_DAY * 100, 2),

    ROUND(AVG_SHARE * 100, 2),

    ROUND(IMPACT * 100, 2),

    CURRENT_TIMESTAMP()

FROM with_cagr;


-- =========================================================
-- 5. COMPANY LEVEL PERFORMANCE
-- =========================================================

INSERT OVERWRITE INTO ANALYTICS.COMPANY_PERFORMANCE (
    SYMBOL,
    COMPANY_NAME,
    CURRENT_SECTOR_CODE,
    SECTOR_NAME,
    IS_CURRENT_INDEX_MEMBER,
    START_DATE,
    END_DATE,
    TRADING_DAYS,
    CUMULATIVE_RETURN_PCT,
    ENDING_WEALTH_FROM_100,
    CAGR_PCT,
    ANNUALIZED_VOLATILITY_PCT,
    SHARPE_RATIO,
    MAX_DRAWDOWN_PCT,
    SHARE_OF_UNIVERSE_TURNOVER_PCT,
    SECTOR_RETURN_RANK,
    OVERALL_RETURN_RANK,
    REFRESHED_AT
)

WITH daily AS (

    SELECT
        f.SYMBOL,
        f.TRADE_DATE,
        f.DAILY_RETURN,
        f.TURNOVER_INR,

        EXP(
            SUM(LN(1 + f.DAILY_RETURN)) OVER (
                PARTITION BY f.SYMBOL
                ORDER BY f.TRADE_DATE
                ROWS BETWEEN UNBOUNDED PRECEDING
                AND CURRENT ROW
            )
        ) AS WEALTH

    FROM CLEAN.VW_STOCK_NORMALIZED f

    JOIN CLEAN.V_DIM_COMPANY_CURRENT c
        ON c.SYMBOL = f.SYMBOL

    WHERE NOT f.IS_DELETED

      AND f.RETURN_QUALITY = 'OK'

      AND f.DAILY_RETURN > -1

),

with_dd AS (

    SELECT
        d.*,

        d.WEALTH / NULLIF(
            MAX(d.WEALTH) OVER (
                PARTITION BY d.SYMBOL
                ORDER BY d.TRADE_DATE
                ROWS BETWEEN UNBOUNDED PRECEDING
                AND CURRENT ROW
            ),
            0
        ) - 1 AS DRAWDOWN

    FROM daily d

),

stats AS (

    SELECT
        SYMBOL,

        MIN(TRADE_DATE) AS START_DATE,

        MAX(TRADE_DATE) AS END_DATE,

        COUNT(*) AS TRADING_DAYS,

        EXP(
            SUM(LN(1 + DAILY_RETURN))
        ) AS GROWTH,

        STDDEV(DAILY_RETURN)
            * SQRT($TRADING_DAYS) AS VOL,

        MIN(DRAWDOWN) AS MAX_DD,

        SUM(TURNOVER_INR) AS TOTAL_TURNOVER

    FROM with_dd

    GROUP BY SYMBOL

),

universe AS (

    SELECT
        SUM(TOTAL_TURNOVER) AS UNIVERSE_TURNOVER

    FROM stats

),

scored AS (

    SELECT
        s.*,

        POWER(
            s.GROWTH,
            365.25 / NULLIF(
                DATEDIFF(
                    day,
                    s.START_DATE,
                    s.END_DATE
                ),
                0
            )
        ) - 1 AS CAGR,

        c.COMPANY_NAME,
        c.SECTOR_CODE,
        c.SECTOR_NAME,
        c.IS_INDEX_MEMBER

    FROM stats s

    JOIN CLEAN.V_DIM_COMPANY_CURRENT c
        ON c.SYMBOL = s.SYMBOL

)

SELECT
    sc.SYMBOL,
    sc.COMPANY_NAME,
    sc.SECTOR_CODE,
    sc.SECTOR_NAME,
    sc.IS_INDEX_MEMBER,
    sc.START_DATE,
    sc.END_DATE,
    sc.TRADING_DAYS,

    ROUND((sc.GROWTH - 1) * 100, 2),

    ROUND(sc.GROWTH * 100, 2),

    ROUND(sc.CAGR * 100, 2),

    ROUND(sc.VOL * 100, 2),

    ROUND(
        (sc.CAGR - $RISK_FREE_RATE)
        / NULLIF(sc.VOL, 0),
        2
    ),

    ROUND(sc.MAX_DD * 100, 2),

    ROUND(
        sc.TOTAL_TURNOVER
        / NULLIF(u.UNIVERSE_TURNOVER, 0)
        * 100,
        2
    ),

    RANK() OVER (
        PARTITION BY sc.SECTOR_CODE
        ORDER BY sc.GROWTH DESC
    ),

    RANK() OVER (
        ORDER BY sc.GROWTH DESC
    ),

    CURRENT_TIMESTAMP()

FROM scored sc

CROSS JOIN universe u;


-- =========================================================
-- COMMIT ALL ANALYTICS TABLES
-- =========================================================

COMMIT;

RETURN 'ALL FIVE ANALYTICS TABLES REFRESHED SUCCESSFULLY';

EXCEPTION
    WHEN OTHER THEN
        ROLLBACK;
        RAISE;

END;
$$;


-- =========================================================
-- FINAL VALIDATION
-- =========================================================

SELECT
    'FACT_STOCK_DAILY' AS TABLE_NAME,
    COUNT(*) AS RECORD_COUNT
FROM CLEAN.FACT_STOCK_DAILY

UNION ALL

SELECT
    'DIM_COMPANY',
    COUNT(*)
FROM CLEAN.DIM_COMPANY

UNION ALL

SELECT
    'FACT_SECTOR_DAILY',
    COUNT(*)
FROM CLEAN.FACT_SECTOR_DAILY

UNION ALL

SELECT
    'SECTOR_DAILY_PERFORMANCE',
    COUNT(*)
FROM ANALYTICS.SECTOR_DAILY_PERFORMANCE

UNION ALL

SELECT
    'SECTOR_ANNUAL_PERFORMANCE',
    COUNT(*)
FROM ANALYTICS.SECTOR_ANNUAL_PERFORMANCE

UNION ALL

SELECT
    'SECTOR_ERA_PERFORMANCE',
    COUNT(*)
FROM ANALYTICS.SECTOR_ERA_PERFORMANCE

UNION ALL

SELECT
    'SECTOR_SCORECARD',
    COUNT(*)
FROM ANALYTICS.SECTOR_SCORECARD

UNION ALL

SELECT
    'COMPANY_PERFORMANCE',
    COUNT(*)
FROM ANALYTICS.COMPANY_PERFORMANCE;