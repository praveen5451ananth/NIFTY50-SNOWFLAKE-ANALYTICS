USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;

-- Python simulation run ID

SET RUN_ID = '326da991-fb9b-4b73-b166-284f85502196';

SET TRADING_DAYS = 252;
SET RISK_FREE_RATE = 0.06;


EXECUTE IMMEDIATE $$
DECLARE

    EMPTY_STAGE EXCEPTION (
        -20001,
        'Strategy staging tables are empty'
    );

    INVALID_STAGE EXCEPTION (
        -20002,
        'Strategy staging validation failed'
    );

    PORTFOLIO_COUNT NUMBER;
    HOLDING_COUNT NUMBER;
    INVALID_COUNT NUMBER;

BEGIN

    BEGIN TRANSACTION;

-- =====================================================
-- 1. PRE-PUBLISH VALIDATION
-- =====================================================

    SELECT COUNT(*)
    INTO :PORTFOLIO_COUNT
    FROM STRATEGY.STG_PORTFOLIO_DAILY;

    SELECT COUNT(*)
    INTO :HOLDING_COUNT
    FROM STRATEGY.STG_PORTFOLIO_HOLDING_DAILY;

    IF (
        PORTFOLIO_COUNT = 0
        OR HOLDING_COUNT = 0
    ) THEN

        RAISE EMPTY_STAGE;

    END IF;


    -- Validate duplicate portfolio records

    SELECT COUNT(*)
    INTO :INVALID_COUNT

    FROM (

        SELECT
            STRATEGY_ID,
            TRADE_DATE

        FROM STRATEGY.STG_PORTFOLIO_DAILY

        GROUP BY STRATEGY_ID, TRADE_DATE

        HAVING COUNT(*) > 1

    );

    IF (INVALID_COUNT > 0) THEN

        RAISE INVALID_STAGE;

    END IF;


    -- Validate portfolio weights

    SELECT COUNT(*)
    INTO :INVALID_COUNT

    FROM (

        SELECT
            STRATEGY_ID,
            TRADE_DATE

        FROM STRATEGY.STG_PORTFOLIO_HOLDING_DAILY

        GROUP BY STRATEGY_ID, TRADE_DATE

        HAVING ABS(SUM(ACTUAL_WEIGHT) - 1)
            > 0.000001

        OR COUNT_IF(ACTUAL_WEIGHT IS NULL) > 0

    );

    IF (INVALID_COUNT > 0) THEN

        RAISE INVALID_STAGE;

    END IF;


-- =====================================================
-- 2. PUBLISH PORTFOLIO DAILY FACT
-- =====================================================

INSERT OVERWRITE INTO STRATEGY.FACT_PORTFOLIO_DAILY (

    STRATEGY_ID,
    TRADE_DATE,
    PORTFOLIO_VALUE,
    DAILY_RETURN,
    BUY_HOLD_VALUE,
    BUY_HOLD_RETURN,
    TRANSACTION_COST,
    IS_REVIEW_DAY,
    IS_REBALANCE_DAY,
    RUN_ID,
    REFRESHED_AT

)

SELECT

    STRATEGY_ID,
    TRADE_DATE,
    PORTFOLIO_VALUE,
    DAILY_RETURN,
    BUY_HOLD_VALUE,
    BUY_HOLD_RETURN,
    TRANSACTION_COST,
    IS_REVIEW_DAY,
    IS_REBALANCE_DAY,
    $RUN_ID,
    CURRENT_TIMESTAMP()

FROM STRATEGY.STG_PORTFOLIO_DAILY;


-- =====================================================
-- 3. PUBLISH PORTFOLIO HOLDING FACT
-- =====================================================

INSERT OVERWRITE INTO
STRATEGY.FACT_PORTFOLIO_HOLDING_DAILY (

    STRATEGY_ID,
    TRADE_DATE,
    SECTOR_CODE,
    SLEEVE_VALUE,
    ACTUAL_WEIGHT,
    TARGET_WEIGHT,
    DRIFT,
    RUN_ID

)

SELECT

    STRATEGY_ID,
    TRADE_DATE,
    SECTOR_CODE,
    SLEEVE_VALUE,
    ACTUAL_WEIGHT,
    TARGET_WEIGHT,
    DRIFT,
    $RUN_ID

FROM STRATEGY.STG_PORTFOLIO_HOLDING_DAILY;


-- =====================================================
-- 4. PUBLISH REBALANCE EVENTS
-- =====================================================

INSERT OVERWRITE INTO
STRATEGY.FACT_REBALANCE_EVENT (

    STRATEGY_ID,
    REVIEW_DATE,
    SECTOR_CODE,
    WEIGHT_BEFORE,
    TARGET_WEIGHT,
    WEIGHT_DIFFERENCE,
    MAX_ABS_DRIFT,
    REBALANCE_ACTION,
    TRADE_VALUE,
    TRANSACTION_COST,
    IS_EXECUTED,
    RUN_ID

)

SELECT

    STRATEGY_ID,
    REVIEW_DATE,
    SECTOR_CODE,
    WEIGHT_BEFORE,
    TARGET_WEIGHT,
    WEIGHT_DIFFERENCE,
    MAX_ABS_DRIFT,
    REBALANCE_ACTION,
    TRADE_VALUE,
    TRANSACTION_COST,
    IS_EXECUTED,
    $RUN_ID

FROM STRATEGY.STG_REBALANCE_EVENT;


-- =====================================================
-- 5. GENERATE STRATEGY SCORECARD
-- =====================================================

INSERT OVERWRITE INTO STRATEGY.STRATEGY_SCORECARD (

    STRATEGY_ID,
    STRATEGY_NAME,
    START_DATE,
    END_DATE,
    ENDING_VALUE,
    BUY_HOLD_ENDING_VALUE,
    CAGR_PCT,
    BUY_HOLD_CAGR_PCT,
    VOLATILITY_PCT,
    BUY_HOLD_VOLATILITY_PCT,
    SHARPE_RATIO,
    BUY_HOLD_SHARPE_RATIO,
    MAX_DRAWDOWN_PCT,
    BUY_HOLD_MAX_DRAWDOWN_PCT,
    REVIEWS_HELD,
    REBALANCES_EXECUTED,
    TOTAL_TRANSACTION_COST,
    REFRESHED_AT

)

WITH daily AS (

    SELECT

        p.*,

        -- Rebalanced portfolio drawdown

        PORTFOLIO_VALUE /

        NULLIF(

            MAX(PORTFOLIO_VALUE) OVER (

                PARTITION BY STRATEGY_ID

                ORDER BY TRADE_DATE

                ROWS BETWEEN UNBOUNDED PRECEDING
                AND CURRENT ROW

            ),

            0

        ) - 1 AS PORTFOLIO_DRAWDOWN,


        -- Buy and hold drawdown

        BUY_HOLD_VALUE /

        NULLIF(

            MAX(BUY_HOLD_VALUE) OVER (

                PARTITION BY STRATEGY_ID

                ORDER BY TRADE_DATE

                ROWS BETWEEN UNBOUNDED PRECEDING
                AND CURRENT ROW

            ),

            0

        ) - 1 AS BUY_HOLD_DRAWDOWN

    FROM STRATEGY.FACT_PORTFOLIO_DAILY p

),

stats AS (

    SELECT

        STRATEGY_ID,

        MIN(TRADE_DATE) AS START_DATE,

        MAX(TRADE_DATE) AS END_DATE,


        -- Initial portfolio values

        MIN_BY(
            PORTFOLIO_VALUE,
            TRADE_DATE
        ) AS INITIAL_VALUE,

        MIN_BY(
            BUY_HOLD_VALUE,
            TRADE_DATE
        ) AS BUY_HOLD_INITIAL_VALUE,


        -- Final portfolio values

        MAX_BY(
            PORTFOLIO_VALUE,
            TRADE_DATE
        ) AS ENDING_VALUE,

        MAX_BY(
            BUY_HOLD_VALUE,
            TRADE_DATE
        ) AS BUY_HOLD_ENDING_VALUE,


        -- Annualized volatility

        STDDEV(DAILY_RETURN)
            * SQRT($TRADING_DAYS) AS VOL,

        STDDEV(BUY_HOLD_RETURN)
            * SQRT($TRADING_DAYS) AS BH_VOL,


        -- Maximum drawdown

        MIN(PORTFOLIO_DRAWDOWN)
            AS MAX_DD,

        MIN(BUY_HOLD_DRAWDOWN)
            AS BH_MAX_DD,


        -- Review and rebalance counts

        COALESCE(
            COUNT_IF(IS_REVIEW_DAY),
            0
        ) AS REVIEWS_HELD,

        COALESCE(
            COUNT_IF(IS_REBALANCE_DAY),
            0
        ) AS REBALANCES_EXECUTED,


        -- Total transaction cost

        SUM(TRANSACTION_COST)
            AS TOTAL_TRANSACTION_COST

    FROM daily

    GROUP BY STRATEGY_ID

),

metrics AS (

    SELECT

        s.*,

        -- Rebalanced portfolio CAGR

        POWER(

            ENDING_VALUE /
            NULLIF(INITIAL_VALUE, 0),

            365.25 /

            NULLIF(

                DATEDIFF(
                    DAY,
                    START_DATE,
                    END_DATE
                ),

                0

            )

        ) - 1 AS CAGR,


        -- Buy and hold CAGR

        POWER(

            BUY_HOLD_ENDING_VALUE /
            NULLIF(BUY_HOLD_INITIAL_VALUE, 0),

            365.25 /

            NULLIF(

                DATEDIFF(
                    DAY,
                    START_DATE,
                    END_DATE
                ),

                0

            )

        ) - 1 AS BH_CAGR

    FROM stats s

)

SELECT

    m.STRATEGY_ID,

    d.STRATEGY_NAME,

    m.START_DATE,

    m.END_DATE,

    ROUND(m.ENDING_VALUE, 2),

    ROUND(m.BUY_HOLD_ENDING_VALUE, 2),

    ROUND(m.CAGR * 100, 2),

    ROUND(m.BH_CAGR * 100, 2),

    ROUND(m.VOL * 100, 2),

    ROUND(m.BH_VOL * 100, 2),


    -- Approximate Sharpe ratios

    ROUND(

        (m.CAGR - $RISK_FREE_RATE)
        / NULLIF(m.VOL, 0),

        2

    ),

    ROUND(

        (m.BH_CAGR - $RISK_FREE_RATE)
        / NULLIF(m.BH_VOL, 0),

        2

    ),


    -- Drawdown percentage

    ROUND(m.MAX_DD * 100, 2),

    ROUND(m.BH_MAX_DD * 100, 2),


    -- Rebalance statistics

    m.REVIEWS_HELD,

    m.REBALANCES_EXECUTED,

    ROUND(m.TOTAL_TRANSACTION_COST, 2),

    CURRENT_TIMESTAMP()

FROM metrics m

JOIN STRATEGY.DIM_SECTOR_STRATEGY d

    ON m.STRATEGY_ID = d.STRATEGY_ID;


-- =====================================================
-- 6. COMMIT TRANSACTION
-- =====================================================

COMMIT;

RETURN 'ALL STRATEGY RESULTS PUBLISHED SUCCESSFULLY';


-- =====================================================
-- 7. ERROR HANDLING
-- =====================================================

EXCEPTION

    WHEN OTHER THEN

        ROLLBACK;

        RAISE;

END;
$$;


-- =====================================================
-- 8. FINAL RECORD COUNT VALIDATION
-- =====================================================

SELECT
    'DIM_SECTOR_STRATEGY' AS TABLE_NAME,
    COUNT(*) AS RECORD_COUNT
FROM STRATEGY.DIM_SECTOR_STRATEGY

UNION ALL

SELECT
    'SECTOR_TARGET_ALLOCATION',
    COUNT(*)
FROM STRATEGY.SECTOR_TARGET_ALLOCATION

UNION ALL

SELECT
    'FACT_PORTFOLIO_DAILY',
    COUNT(*)
FROM STRATEGY.FACT_PORTFOLIO_DAILY

UNION ALL

SELECT
    'FACT_PORTFOLIO_HOLDING_DAILY',
    COUNT(*)
FROM STRATEGY.FACT_PORTFOLIO_HOLDING_DAILY

UNION ALL

SELECT
    'FACT_REBALANCE_EVENT',
    COUNT(*)
FROM STRATEGY.FACT_REBALANCE_EVENT

UNION ALL

SELECT
    'STRATEGY_SCORECARD',
    COUNT(*)
FROM STRATEGY.STRATEGY_SCORECARD;


-- =====================================================
-- 9. STRATEGY PERFORMANCE COMPARISON
-- =====================================================

SELECT

    STRATEGY_ID,

    STRATEGY_NAME,

    START_DATE,

    END_DATE,

    ENDING_VALUE,

    BUY_HOLD_ENDING_VALUE,

    CAGR_PCT,

    BUY_HOLD_CAGR_PCT,

    VOLATILITY_PCT,

    BUY_HOLD_VOLATILITY_PCT,

    SHARPE_RATIO,

    BUY_HOLD_SHARPE_RATIO,

    MAX_DRAWDOWN_PCT,

    BUY_HOLD_MAX_DRAWDOWN_PCT,

    REVIEWS_HELD,

    REBALANCES_EXECUTED,

    TOTAL_TRANSACTION_COST

FROM STRATEGY.STRATEGY_SCORECARD;


-- =====================================================
-- 10. RUN ID TRACEABILITY
-- =====================================================

SELECT

    RUN_ID,

    COUNT(*) AS RECORD_COUNT

FROM STRATEGY.FACT_PORTFOLIO_DAILY

GROUP BY RUN_ID;