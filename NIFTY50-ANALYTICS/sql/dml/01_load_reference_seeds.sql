-- =============================================================================
-- PROJECT : NIFTY 50 STOCK MARKET ANALYTICS
-- FILE    : 01_load_reference_seeds.sql
-- PURPOSE : Load reference and strategy configuration data
-- METHOD  : SCD TYPE 1, MERGE, DELETE
-- SOURCE  : UTIL.SEED_STAGE
-- PREREQUISITE: All six seed CSV files must be uploaded to SEED_STAGE
-- =============================================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;
USE SCHEMA UTIL;

-- =============================================================================
-- 1. VERIFY SEED FILES
-- =============================================================================

LIST @UTIL.SEED_STAGE;

-- =============================================================================
-- START TRANSACTION
-- =============================================================================

BEGIN;

-- =============================================================================
-- 2. DIM_SECTOR - SCD TYPE 1
-- =============================================================================

MERGE INTO CLEAN.DIM_SECTOR t
USING (
    SELECT
        UPPER(TRIM(s.$1)) AS SECTOR_CODE,
        TRIM(s.$2) AS SECTOR_NAME,
        TRIM(s.$3) AS SECTOR_DESCRIPTION
    FROM @UTIL.SEED_STAGE/sector_master.csv
    (FILE_FORMAT => 'UTIL.FF_SEED_CSV') s
) src
ON t.SECTOR_CODE = src.SECTOR_CODE

WHEN MATCHED AND (
       NOT EQUAL_NULL(t.SECTOR_NAME, src.SECTOR_NAME)
    OR NOT EQUAL_NULL(t.SECTOR_DESCRIPTION, src.SECTOR_DESCRIPTION)
)
THEN UPDATE SET
    t.SECTOR_NAME = src.SECTOR_NAME,
    t.SECTOR_DESCRIPTION = src.SECTOR_DESCRIPTION,
    t.UPDATED_AT = CURRENT_TIMESTAMP()

WHEN NOT MATCHED THEN INSERT (
    SECTOR_CODE,
    SECTOR_NAME,
    SECTOR_DESCRIPTION,
    CREATED_AT,
    UPDATED_AT
)
VALUES (
    src.SECTOR_CODE,
    src.SECTOR_NAME,
    src.SECTOR_DESCRIPTION,
    CURRENT_TIMESTAMP(),
    CURRENT_TIMESTAMP()
);


-- =============================================================================
-- 3. INDUSTRY_SECTOR_MAP
-- =============================================================================

MERGE INTO CLEAN.INDUSTRY_SECTOR_MAP t
USING (
    SELECT
        UPPER(REGEXP_REPLACE(s.$1, '[^A-Za-z]', '')) AS INDUSTRY_KEY,
        TRIM(s.$1) AS NSE_INDUSTRY,
        UPPER(TRIM(s.$2)) AS SECTOR_CODE
    FROM @UTIL.SEED_STAGE/industry_sector_map.csv
    (FILE_FORMAT => 'UTIL.FF_SEED_CSV') s

    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY UPPER(REGEXP_REPLACE(s.$1, '[^A-Za-z]', ''))
        ORDER BY s.$1
    ) = 1
) src
ON t.INDUSTRY_KEY = src.INDUSTRY_KEY

WHEN MATCHED AND (
       NOT EQUAL_NULL(t.SECTOR_CODE, src.SECTOR_CODE)
    OR NOT EQUAL_NULL(t.NSE_INDUSTRY, src.NSE_INDUSTRY)
)
THEN UPDATE SET
    t.SECTOR_CODE = src.SECTOR_CODE,
    t.NSE_INDUSTRY = src.NSE_INDUSTRY,
    t.UPDATED_AT = CURRENT_TIMESTAMP()

WHEN NOT MATCHED THEN INSERT (
    INDUSTRY_KEY,
    NSE_INDUSTRY,
    SECTOR_CODE,
    UPDATED_AT
)
VALUES (
    src.INDUSTRY_KEY,
    src.NSE_INDUSTRY,
    src.SECTOR_CODE,
    CURRENT_TIMESTAMP()
);

-- Remove obsolete industry mappings

DELETE FROM CLEAN.INDUSTRY_SECTOR_MAP
WHERE INDUSTRY_KEY NOT IN (
    SELECT UPPER(REGEXP_REPLACE(s.$1, '[^A-Za-z]', ''))
    FROM @UTIL.SEED_STAGE/industry_sector_map.csv
    (FILE_FORMAT => 'UTIL.FF_SEED_CSV') s
);


-- =============================================================================
-- 4. SYMBOL_ALIAS
-- =============================================================================

MERGE INTO CLEAN.SYMBOL_ALIAS t
USING (
    SELECT
        UPPER(TRIM(s.$1)) AS OLD_SYMBOL,
        UPPER(TRIM(s.$2)) AS NEW_SYMBOL,
        TRIM(s.$3) AS NOTE
    FROM @UTIL.SEED_STAGE/symbol_alias.csv
    (FILE_FORMAT => 'UTIL.FF_SEED_CSV') s
) src
ON t.OLD_SYMBOL = src.OLD_SYMBOL

WHEN MATCHED AND (
       NOT EQUAL_NULL(t.NEW_SYMBOL, src.NEW_SYMBOL)
    OR NOT EQUAL_NULL(t.NOTE, src.NOTE)
)
THEN UPDATE SET
    t.NEW_SYMBOL = src.NEW_SYMBOL,
    t.NOTE = src.NOTE,
    t.UPDATED_AT = CURRENT_TIMESTAMP()

WHEN NOT MATCHED THEN INSERT (
    OLD_SYMBOL,
    NEW_SYMBOL,
    NOTE,
    UPDATED_AT
)
VALUES (
    src.OLD_SYMBOL,
    src.NEW_SYMBOL,
    src.NOTE,
    CURRENT_TIMESTAMP()
);

-- Remove obsolete symbol aliases

DELETE FROM CLEAN.SYMBOL_ALIAS
WHERE OLD_SYMBOL NOT IN (
    SELECT UPPER(TRIM(s.$1))
    FROM @UTIL.SEED_STAGE/symbol_alias.csv
    (FILE_FORMAT => 'UTIL.FF_SEED_CSV') s
);


-- =============================================================================
-- 5. DIM_MARKET_ERA
-- =============================================================================

MERGE INTO CLEAN.DIM_MARKET_ERA t
USING (
    SELECT
        s.$1::NUMBER AS ERA_ID,
        TRIM(s.$2) AS ERA_NAME,
        s.$3::DATE AS START_DATE,
        s.$4::DATE AS END_DATE
    FROM @UTIL.SEED_STAGE/market_eras.csv
    (FILE_FORMAT => 'UTIL.FF_SEED_CSV') s
) src
ON t.ERA_ID = src.ERA_ID

WHEN MATCHED AND (
       NOT EQUAL_NULL(t.ERA_NAME, src.ERA_NAME)
    OR NOT EQUAL_NULL(t.START_DATE, src.START_DATE)
    OR NOT EQUAL_NULL(t.END_DATE, src.END_DATE)
)
THEN UPDATE SET
    t.ERA_NAME = src.ERA_NAME,
    t.START_DATE = src.START_DATE,
    t.END_DATE = src.END_DATE,
    t.UPDATED_AT = CURRENT_TIMESTAMP()

WHEN NOT MATCHED THEN INSERT (
    ERA_ID,
    ERA_NAME,
    START_DATE,
    END_DATE,
    UPDATED_AT
)
VALUES (
    src.ERA_ID,
    src.ERA_NAME,
    src.START_DATE,
    src.END_DATE,
    CURRENT_TIMESTAMP()
);

-- Remove obsolete market eras

DELETE FROM CLEAN.DIM_MARKET_ERA
WHERE ERA_ID NOT IN (
    SELECT s.$1::NUMBER
    FROM @UTIL.SEED_STAGE/market_eras.csv
    (FILE_FORMAT => 'UTIL.FF_SEED_CSV') s
);


-- =============================================================================
-- 6. DIM_STRATEGY - SCD TYPE 1
-- =============================================================================

MERGE INTO STRATEGY.DIM_STRATEGY t
USING (
    SELECT
        UPPER(TRIM(s.$1)) AS STRATEGY_ID,
        TRIM(s.$2) AS STRATEGY_NAME,
        TRIM(s.$3) AS DESCRIPTION,
        UPPER(TRIM(s.$4)) AS REBALANCE_FREQUENCY,
        s.$5::FLOAT AS DRIFT_THRESHOLD,
        s.$6::FLOAT AS TRANSACTION_COST_BPS,
        s.$7::FLOAT AS INITIAL_CAPITAL,
        s.$8::DATE AS START_DATE,
        TO_BOOLEAN(s.$9) AS IS_ACTIVE
    FROM @UTIL.SEED_STAGE/strategies.csv
    (FILE_FORMAT => 'UTIL.FF_SEED_CSV') s
) src
ON t.STRATEGY_ID = src.STRATEGY_ID

WHEN MATCHED AND (
       NOT EQUAL_NULL(t.STRATEGY_NAME, src.STRATEGY_NAME)
    OR NOT EQUAL_NULL(t.DESCRIPTION, src.DESCRIPTION)
    OR NOT EQUAL_NULL(t.REBALANCE_FREQUENCY, src.REBALANCE_FREQUENCY)
    OR NOT EQUAL_NULL(t.DRIFT_THRESHOLD, src.DRIFT_THRESHOLD)
    OR NOT EQUAL_NULL(t.TRANSACTION_COST_BPS, src.TRANSACTION_COST_BPS)
    OR NOT EQUAL_NULL(t.INITIAL_CAPITAL, src.INITIAL_CAPITAL)
    OR NOT EQUAL_NULL(t.START_DATE, src.START_DATE)
    OR NOT EQUAL_NULL(t.IS_ACTIVE, src.IS_ACTIVE)
)
THEN UPDATE SET
    t.STRATEGY_NAME = src.STRATEGY_NAME,
    t.DESCRIPTION = src.DESCRIPTION,
    t.REBALANCE_FREQUENCY = src.REBALANCE_FREQUENCY,
    t.DRIFT_THRESHOLD = src.DRIFT_THRESHOLD,
    t.TRANSACTION_COST_BPS = src.TRANSACTION_COST_BPS,
    t.INITIAL_CAPITAL = src.INITIAL_CAPITAL,
    t.START_DATE = src.START_DATE,
    t.IS_ACTIVE = src.IS_ACTIVE,
    t.UPDATED_AT = CURRENT_TIMESTAMP()

WHEN NOT MATCHED THEN INSERT (
    STRATEGY_ID,
    STRATEGY_NAME,
    DESCRIPTION,
    REBALANCE_FREQUENCY,
    DRIFT_THRESHOLD,
    TRANSACTION_COST_BPS,
    INITIAL_CAPITAL,
    START_DATE,
    IS_ACTIVE,
    UPDATED_AT
)
VALUES (
    src.STRATEGY_ID,
    src.STRATEGY_NAME,
    src.DESCRIPTION,
    src.REBALANCE_FREQUENCY,
    src.DRIFT_THRESHOLD,
    src.TRANSACTION_COST_BPS,
    src.INITIAL_CAPITAL,
    src.START_DATE,
    src.IS_ACTIVE,
    CURRENT_TIMESTAMP()
);


-- =============================================================================
-- 7. STRATEGY_TARGET_ALLOCATION
-- =============================================================================

MERGE INTO STRATEGY.STRATEGY_TARGET_ALLOCATION t
USING (
    SELECT
        UPPER(TRIM(s.$1)) AS STRATEGY_ID,
        UPPER(TRIM(s.$2)) AS SECTOR_CODE,
        s.$3::FLOAT AS TARGET_WEIGHT,
        s.$4::DATE AS EFFECTIVE_FROM
    FROM @UTIL.SEED_STAGE/strategy_target_allocation.csv
    (FILE_FORMAT => 'UTIL.FF_SEED_CSV') s
) src

ON  t.STRATEGY_ID = src.STRATEGY_ID
AND t.SECTOR_CODE = src.SECTOR_CODE
AND t.EFFECTIVE_FROM = src.EFFECTIVE_FROM

WHEN MATCHED AND
    NOT EQUAL_NULL(t.TARGET_WEIGHT, src.TARGET_WEIGHT)
THEN UPDATE SET
    t.TARGET_WEIGHT = src.TARGET_WEIGHT,
    t.UPDATED_AT = CURRENT_TIMESTAMP()

WHEN NOT MATCHED THEN INSERT (
    STRATEGY_ID,
    SECTOR_CODE,
    TARGET_WEIGHT,
    EFFECTIVE_FROM,
    UPDATED_AT
)
VALUES (
    src.STRATEGY_ID,
    src.SECTOR_CODE,
    src.TARGET_WEIGHT,
    src.EFFECTIVE_FROM,
    CURRENT_TIMESTAMP()
);

-- Remove obsolete strategy allocations

DELETE FROM STRATEGY.STRATEGY_TARGET_ALLOCATION
WHERE STRATEGY_ID || '|' || SECTOR_CODE || '|' ||
      TO_CHAR(EFFECTIVE_FROM, 'YYYY-MM-DD') NOT IN (
    SELECT
        UPPER(TRIM(s.$1)) || '|' ||
        UPPER(TRIM(s.$2)) || '|' ||
        TO_CHAR(s.$4::DATE, 'YYYY-MM-DD')
    FROM @UTIL.SEED_STAGE/strategy_target_allocation.csv
    (FILE_FORMAT => 'UTIL.FF_SEED_CSV') s
);


-- =============================================================================
-- 8. COMMIT TRANSACTION
-- =============================================================================

COMMIT;


-- =============================================================================
-- 9. VALIDATE LOADED REFERENCE DATA
-- =============================================================================

SELECT 'DIM_SECTOR' AS TABLE_NAME, COUNT(*) AS ROW_COUNT
FROM CLEAN.DIM_SECTOR

UNION ALL

SELECT 'INDUSTRY_SECTOR_MAP', COUNT(*)
FROM CLEAN.INDUSTRY_SECTOR_MAP

UNION ALL

SELECT 'SYMBOL_ALIAS', COUNT(*)
FROM CLEAN.SYMBOL_ALIAS

UNION ALL

SELECT 'DIM_MARKET_ERA', COUNT(*)
FROM CLEAN.DIM_MARKET_ERA

UNION ALL

SELECT 'DIM_STRATEGY', COUNT(*)
FROM STRATEGY.DIM_STRATEGY

UNION ALL

SELECT 'STRATEGY_TARGET_ALLOCATION', COUNT(*)
FROM STRATEGY.STRATEGY_TARGET_ALLOCATION;


-- =============================================================================
-- 10. VERIFY STRATEGY ALLOCATION
-- Assumption: Target weights are stored between 0 and 1
-- =============================================================================

SELECT
    STRATEGY_ID,
    EFFECTIVE_FROM,
    SUM(TARGET_WEIGHT) AS TOTAL_WEIGHT,
    CASE
        WHEN ABS(SUM(TARGET_WEIGHT) - 1.0) < 0.000001
        THEN 'PASS'
        ELSE 'FAIL'
    END AS VALIDATION_STATUS
FROM STRATEGY.STRATEGY_TARGET_ALLOCATION
GROUP BY STRATEGY_ID, EFFECTIVE_FROM;


-- =============================================================================
-- END OF DML 01 - LOAD REFERENCE SEEDS
-- =============================================================================