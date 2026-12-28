-- =============================================================================
-- PROJECT : NIFTY 50 STOCK MARKET ANALYTICS
-- FILE    : 02_load_dim_date.sql
-- PURPOSE : Populate date dimension
-- METHOD  : Incremental INSERT, Idempotent Loading
-- SOURCE  : Snowflake GENERATOR
-- =============================================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;
USE SCHEMA CLEAN;


-- =============================================================================
-- 1. CONFIGURE DATE RANGE
-- =============================================================================

SET DIM_DATE_START = '2000-01-01';
SET DIM_DATE_END   = '2035-12-31';


-- =============================================================================
-- 2. POPULATE DATE DIMENSION
-- =============================================================================

INSERT INTO CLEAN.DIM_DATE (
    DATE_KEY,
    CALENDAR_DATE,
    YEAR,
    QUARTER,
    MONTH,
    MONTH_NAME,
    DAY_OF_MONTH,
    DAY_OF_WEEK_ISO,
    DAY_NAME,
    WEEK_OF_YEAR_ISO,
    IS_WEEKEND,
    FISCAL_YEAR,
    FISCAL_QUARTER,
    MONTH_START_DATE,
    QUARTER_START_DATE
)

WITH days AS (

    SELECT
        DATEADD(
            DAY,
            ROW_NUMBER() OVER (ORDER BY SEQ4()) - 1,
            $DIM_DATE_START::DATE
        ) AS D

    FROM TABLE(GENERATOR(ROWCOUNT => 20000))

)

SELECT

    TO_NUMBER(TO_CHAR(D, 'YYYYMMDD'))
        AS DATE_KEY,

    D
        AS CALENDAR_DATE,

    YEAR(D)
        AS YEAR,

    QUARTER(D)
        AS QUARTER,

    MONTH(D)
        AS MONTH,

    MONTHNAME(D)
        AS MONTH_NAME,

    DAY(D)
        AS DAY_OF_MONTH,

    DAYOFWEEKISO(D)
        AS DAY_OF_WEEK_ISO,

    DAYNAME(D)
        AS DAY_NAME,

    WEEKISO(D)
        AS WEEK_OF_YEAR_ISO,

    DAYOFWEEKISO(D) IN (6, 7)
        AS IS_WEEKEND,

    YEAR(D) + IFF(MONTH(D) >= 4, 1, 0)
        AS FISCAL_YEAR,

    FLOOR(MOD(MONTH(D) + 8, 12) / 3) + 1
        AS FISCAL_QUARTER,

    DATE_TRUNC('MONTH', D)
        AS MONTH_START_DATE,

    DATE_TRUNC('QUARTER', D)
        AS QUARTER_START_DATE

FROM days

LEFT JOIN CLEAN.DIM_DATE existing
    ON existing.CALENDAR_DATE = days.D

WHERE days.D <= $DIM_DATE_END::DATE
  AND existing.DATE_KEY IS NULL;


-- =============================================================================
-- 3. VALIDATE TOTAL RECORDS AND DATE RANGE
-- =============================================================================

SELECT
    COUNT(*) AS TOTAL_DATES,
    MIN(CALENDAR_DATE) AS START_DATE,
    MAX(CALENDAR_DATE) AS END_DATE,
    COUNT(DISTINCT DATE_KEY) AS UNIQUE_DATE_KEYS
FROM CLEAN.DIM_DATE;


-- =============================================================================
-- 4. CHECK DUPLICATE DATES
-- =============================================================================

SELECT
    CALENDAR_DATE,
    COUNT(*) AS DUPLICATE_COUNT
FROM CLEAN.DIM_DATE
GROUP BY CALENDAR_DATE
HAVING COUNT(*) > 1;


-- =============================================================================
-- 5. CHECK DATE RANGE COMPLETENESS
-- =============================================================================

SELECT
    DATEDIFF(
        DAY,
        $DIM_DATE_START::DATE,
        $DIM_DATE_END::DATE
    ) + 1 AS EXPECTED_DATES,

    COUNT(DISTINCT CALENDAR_DATE) AS ACTUAL_DATES,

    CASE
        WHEN COUNT(DISTINCT CALENDAR_DATE) =
            DATEDIFF(
                DAY,
                $DIM_DATE_START::DATE,
                $DIM_DATE_END::DATE
            ) + 1
        THEN 'PASS'
        ELSE 'FAIL'
    END AS VALIDATION_STATUS

FROM CLEAN.DIM_DATE

WHERE CALENDAR_DATE BETWEEN
    $DIM_DATE_START::DATE AND $DIM_DATE_END::DATE;


-- =============================================================================
-- 6. VERIFY SAMPLE RECORDS
-- =============================================================================

SELECT *
FROM CLEAN.DIM_DATE
ORDER BY CALENDAR_DATE
LIMIT 10;


-- =============================================================================
-- 7. VERIFY INDIAN FINANCIAL YEAR
-- =============================================================================

SELECT
    CALENDAR_DATE,
    YEAR,
    QUARTER,
    FISCAL_YEAR,
    FISCAL_QUARTER
FROM CLEAN.DIM_DATE
WHERE CALENDAR_DATE IN (
    '2025-03-31',
    '2025-04-01',
    '2025-07-01',
    '2025-10-01',
    '2026-01-01'
)
ORDER BY CALENDAR_DATE;


-- =============================================================================
-- END OF DML 02
-- =============================================================================