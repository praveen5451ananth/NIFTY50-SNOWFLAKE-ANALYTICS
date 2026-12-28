-- =============================================================================
-- PROJECT : NIFTY 50 STOCK MARKET ANALYTICS
-- FILE    : 01_load_reference_seeds.sql
-- PURPOSE : Load core reference dimensions
-- METHOD  : SCD TYPE 1 / MERGE
-- SOURCE  : UTIL.SEED_STAGE
-- =============================================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;
USE SCHEMA UTIL;

LIST @UTIL.SEED_STAGE;

EXECUTE IMMEDIATE $$
BEGIN

BEGIN TRANSACTION;

-- =============================================================================
-- 1. DIM_SECTOR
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
    OR NOT EQUAL_NULL(
        t.SECTOR_DESCRIPTION,
        src.SECTOR_DESCRIPTION
    )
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
-- 2. INDUSTRY_SECTOR_MAP
-- =============================================================================

MERGE INTO CLEAN.INDUSTRY_SECTOR_MAP t
USING (
    SELECT
        UPPER(
            REGEXP_REPLACE(s.$1, '[^A-Za-z]', '')
        ) AS INDUSTRY_KEY,

        TRIM(s.$1) AS NSE_INDUSTRY,
        UPPER(TRIM(s.$2)) AS SECTOR_CODE

    FROM @UTIL.SEED_STAGE/industry_sector_map.csv
    (FILE_FORMAT => 'UTIL.FF_SEED_CSV') s

    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY UPPER(
            REGEXP_REPLACE(s.$1, '[^A-Za-z]', '')
        )
        ORDER BY s.$1
    ) = 1
) src

ON t.INDUSTRY_KEY = src.INDUSTRY_KEY

WHEN MATCHED AND (
       NOT EQUAL_NULL(t.NSE_INDUSTRY, src.NSE_INDUSTRY)
    OR NOT EQUAL_NULL(t.SECTOR_CODE, src.SECTOR_CODE)
)
THEN UPDATE SET
    t.NSE_INDUSTRY = src.NSE_INDUSTRY,
    t.SECTOR_CODE = src.SECTOR_CODE,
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

-- =============================================================================
-- 3. SYMBOL_ALIAS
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

-- =============================================================================
-- 4. DIM_MARKET_ERA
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

-- =============================================================================
-- 5. COMMIT TRANSACTION
-- =============================================================================

COMMIT;

RETURN 'CORE REFERENCE SEEDS LOADED SUCCESSFULLY';

EXCEPTION
    WHEN OTHER THEN
        ROLLBACK;
        RAISE;

END;
$$;

-- =============================================================================
-- 6. VALIDATE REFERENCE TABLES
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
FROM CLEAN.DIM_MARKET_ERA;

-- =============================================================================
-- 7. VALIDATE COMPANY SECTOR MAPPING
-- =============================================================================

SELECT
    s.SECTOR_CODE,
    COUNT(*) AS COMPANY_COUNT
FROM CLEAN.STG_COMPANY s
LEFT JOIN CLEAN.DIM_SECTOR d
    ON s.SECTOR_CODE = d.SECTOR_CODE
WHERE d.SECTOR_CODE IS NULL
GROUP BY s.SECTOR_CODE;

-- =============================================================================
-- END OF DML 01
-- =============================================================================