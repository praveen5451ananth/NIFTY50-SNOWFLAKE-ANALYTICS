-- ============================================================
-- DML 20 | COMPANY MASTER BATCH INGESTION
-- Internal Seed Stage -> RAW.COMPANY_LANDING
-- ============================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;
USE SCHEMA RAW;

COPY INTO RAW.COMPANY_LANDING (
    SNAPSHOT_DATE,
    SNAPSHOT_TYPE,
    SYMBOL,
    COMPANY_NAME,
    NSE_INDUSTRY,
    SECTOR_CODE,
    ISIN,
    IS_INDEX_MEMBER,
    SOURCE_SYSTEM,
    SOURCE_FILE,
    FILE_ROW_NUMBER
)

FROM (

    SELECT
        t.$1,
        t.$2,
        t.$3,
        t.$4,
        t.$5,
        t.$6,
        t.$7,
        t.$8,
        t.$9,
        METADATA$FILENAME,
        METADATA$FILE_ROW_NUMBER

    FROM @UTIL.SEED_STAGE t

)

FILES = ('company_master_seed.csv')

FILE_FORMAT = (
    FORMAT_NAME = 'UTIL.FF_SEED_CSV'
)

ON_ERROR = 'ABORT_STATEMENT'

FORCE = FALSE;


SELECT COUNT(*) AS COMPANY_RAW_RECORDS
FROM RAW.COMPANY_LANDING;

SELECT COUNT(*) AS COMPANY_CDC_RECORDS
FROM RAW.COMPANY_LANDING_STREAM;

SELECT *
FROM RAW.COMPANY_LANDING
LIMIT 10;