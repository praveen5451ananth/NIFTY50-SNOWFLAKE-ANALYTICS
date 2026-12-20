USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;

-- =====================================================
-- 1. CHECK EXISTING UTILITY TABLES
-- =====================================================

SHOW TABLES IN SCHEMA UTIL;


-- =====================================================
-- 2. CHECK ALL UTILITY TABLE SCHEMAS
-- =====================================================

SELECT
    TABLE_NAME,
    ORDINAL_POSITION,
    COLUMN_NAME,
    DATA_TYPE,
    IS_NULLABLE
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'UTIL'
AND TABLE_NAME IN (
    'PIPELINE_RUN',
    'STEP_AUDIT',
    'BATCH_AUDIT',
    'FILE_MANIFEST',
    'LOAD_WATERMARK',
    'CDC_CHANGE_LOG',
    'DQ_RESULTS',
    'DQ_REJECTED_ROWS'
)
ORDER BY TABLE_NAME, ORDINAL_POSITION;


-- =====================================================
-- 3. CHECK EXISTING AUDIT RECORDS
-- =====================================================

SELECT
    'PIPELINE_RUN' AS TABLE_NAME,
    COUNT(*) AS RECORD_COUNT
FROM UTIL.PIPELINE_RUN

UNION ALL

SELECT
    'STEP_AUDIT',
    COUNT(*)
FROM UTIL.STEP_AUDIT

UNION ALL

SELECT
    'BATCH_AUDIT',
    COUNT(*)
FROM UTIL.BATCH_AUDIT

UNION ALL

SELECT
    'FILE_MANIFEST',
    COUNT(*)
FROM UTIL.FILE_MANIFEST

UNION ALL

SELECT
    'LOAD_WATERMARK',
    COUNT(*)
FROM UTIL.LOAD_WATERMARK

UNION ALL

SELECT
    'CDC_CHANGE_LOG',
    COUNT(*)
FROM UTIL.CDC_CHANGE_LOG

UNION ALL

SELECT
    'DQ_RESULTS',
    COUNT(*)
FROM UTIL.DQ_RESULTS

UNION ALL

SELECT
    'DQ_REJECTED_ROWS',
    COUNT(*)
FROM UTIL.DQ_REJECTED_ROWS;


-- =====================================================
-- 4. CHECK FILE MANIFEST
-- =====================================================

SELECT
    FILE_NAME,
    FILE_TYPE,
    SOURCE_SYSTEM,
    BATCH_ID,
    FILE_STATUS,
    ROWS_LOADED,
    REGISTERED_AT,
    LOADED_AT
FROM UTIL.FILE_MANIFEST;


-- =====================================================
-- 5. CHECK CDC CHANGE SUMMARY
-- =====================================================

SELECT
    BATCH_ID,
    TABLE_NAME,
    CHANGE_TYPE,
    COUNT(*) AS TOTAL_CHANGES
FROM UTIL.CDC_CHANGE_LOG
GROUP BY
    BATCH_ID,
    TABLE_NAME,
    CHANGE_TYPE
ORDER BY
    BATCH_ID,
    TABLE_NAME,
    CHANGE_TYPE;


-- =====================================================
-- 6. CHECK EXISTING WATERMARK
-- =====================================================

SELECT *
FROM UTIL.LOAD_WATERMARK;