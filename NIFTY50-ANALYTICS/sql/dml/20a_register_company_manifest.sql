USE DATABASE NIFTY50_DB;

INSERT INTO UTIL.FILE_MANIFEST (
    FILE_NAME,
    FILE_PATH,
    STAGE_PATH,
    FILE_TYPE,
    SOURCE_SYSTEM,
    ROW_COUNT,
    MIN_BUSINESS_DATE,
    MAX_BUSINESS_DATE,
    BATCH_ID,
    FILE_STATUS,
    ROWS_LOADED,
    REGISTERED_AT,
    LOADED_AT
)

WITH file_stats AS (

    SELECT
        COUNT(*) AS ROW_COUNT,

        MIN(TRY_TO_DATE(SNAPSHOT_DATE))
            AS MIN_DATE,

        MAX(TRY_TO_DATE(SNAPSHOT_DATE))
            AS MAX_DATE,

        MAX(SOURCE_SYSTEM)
            AS SOURCE_SYSTEM

    FROM RAW.COMPANY_LANDING

    WHERE SPLIT_PART(SOURCE_FILE, '/', -1)
        = 'company_master_seed.csv'

)

SELECT
    'company_master_seed.csv',
    '@UTIL.SEED_STAGE/company_master_seed.csv',
    'company_master_seed.csv',
    'COMPANY',
    s.SOURCE_SYSTEM,
    s.ROW_COUNT,
    s.MIN_DATE,
    s.MAX_DATE,
    'COMPANY_BATCH_001',
    'LOADED',
    s.ROW_COUNT,
    CURRENT_TIMESTAMP(),
    CURRENT_TIMESTAMP()

FROM file_stats s

WHERE s.ROW_COUNT > 0

AND NOT EXISTS (

    SELECT 1
    FROM UTIL.FILE_MANIFEST

    WHERE FILE_NAME = 'company_master_seed.csv'
      AND BATCH_ID = 'COMPANY_BATCH_001'
      AND FILE_TYPE = 'COMPANY'

);

SELECT
    FILE_NAME,
    FILE_TYPE,
    BATCH_ID,
    FILE_STATUS,
    ROWS_LOADED
FROM UTIL.FILE_MANIFEST;