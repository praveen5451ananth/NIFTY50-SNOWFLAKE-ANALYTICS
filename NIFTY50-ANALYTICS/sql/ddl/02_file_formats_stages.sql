
-- =============================================================================
-- DDL 02 | FILE FORMATS AND INTERNAL STAGES
-- Project : NIFTY50 Stock Market Analytics
-- Execute as : ACCOUNTADMIN
-- =============================================================================

USE ROLE ACCOUNTADMIN;

USE DATABASE NIFTY50_DB;

-- =============================================================================
-- 1. LANDING CSV FILE FORMAT
-- =============================================================================

CREATE FILE FORMAT IF NOT EXISTS NIFTY50_DB.RAW.FF_LANDING_CSV
    TYPE = CSV
    SKIP_HEADER = 1
    FIELD_DELIMITER = ','
    FIELD_OPTIONALLY_ENCLOSED_BY = '"'
    TRIM_SPACE = TRUE
    NULL_IF = ('', 'NULL', 'null', 'NA', '-')
    EMPTY_FIELD_AS_NULL = TRUE
    ERROR_ON_COLUMN_COUNT_MISMATCH = TRUE
    ENCODING = 'UTF8'
    COMMENT = 'NIFTY50 raw stock market landing CSV format';

-- =============================================================================
-- 2. REFERENCE SEED CSV FILE FORMAT
-- =============================================================================

CREATE FILE FORMAT IF NOT EXISTS NIFTY50_DB.UTIL.FF_SEED_CSV
    TYPE = CSV
    SKIP_HEADER = 1
    FIELD_DELIMITER = ','
    FIELD_OPTIONALLY_ENCLOSED_BY = '"'
    TRIM_SPACE = TRUE
    NULL_IF = ('')
    EMPTY_FIELD_AS_NULL = TRUE
    ERROR_ON_COLUMN_COUNT_MISMATCH = TRUE
    ENCODING = 'UTF8'
    COMMENT = 'NIFTY50 reference and seed CSV format';

-- =============================================================================
-- 3. INTERNAL STAGE FOR REFERENCE DATA
-- =============================================================================

CREATE STAGE IF NOT EXISTS NIFTY50_DB.UTIL.SEED_STAGE
    FILE_FORMAT = (
        FORMAT_NAME = 'NIFTY50_DB.UTIL.FF_SEED_CSV'
    )
    COMMENT = 'Internal stage for reference seed CSV files';

-- =============================================================================
-- 4. INTERNAL LANDING STAGE
-- =============================================================================

CREATE STAGE IF NOT EXISTS NIFTY50_DB.RAW.NIFTY_INT_STAGE
    FILE_FORMAT = (
        FORMAT_NAME = 'NIFTY50_DB.RAW.FF_LANDING_CSV'
    )
    COMMENT = 'Internal development landing stage for NIFTY50 CSV files';

-- =============================================================================
-- 5. VERIFY FILE FORMATS
-- =============================================================================

SHOW FILE FORMATS IN SCHEMA NIFTY50_DB.RAW;

SHOW FILE FORMATS IN SCHEMA NIFTY50_DB.UTIL;

-- =============================================================================
-- 6. VERIFY STAGES
-- =============================================================================

SHOW STAGES IN SCHEMA NIFTY50_DB.RAW;

SHOW STAGES IN SCHEMA NIFTY50_DB.UTIL;

-- =============================================================================
-- END DDL 02
-- =============================================================================
