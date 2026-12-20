-- DML 21: COMPANY CDC PROCESSING
-- RAW.COMPANY_LANDING_STREAM -> CLEAN.STG_COMPANY

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;
USE SCHEMA CLEAN;

BEGIN TRANSACTION;

DELETE FROM CLEAN.STG_COMPANY
WHERE MERGED_AT IS NOT NULL;

INSERT INTO CLEAN.STG_COMPANY (
    BATCH_ID,
    SNAPSHOT_DATE,
    SNAPSHOT_TYPE,
    SYMBOL,
    SOURCE_SYMBOL,
    COMPANY_NAME,
    ISIN,
    NSE_INDUSTRY,
    SECTOR_CODE,
    IS_INDEX_MEMBER,
    REJECT_REASON,
    SOURCE_SYSTEM,
    SOURCE_FILE,
    FILE_ROW_NUMBER,
    FILE_REGISTERED_AT,
    STAGED_AT,
    MERGED_AT
)

WITH manifest AS (

    SELECT
        FILE_NAME,
        BATCH_ID,
        REGISTERED_AT
    FROM UTIL.FILE_MANIFEST
    WHERE FILE_TYPE = 'COMPANY'

    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY FILE_NAME
        ORDER BY REGISTERED_AT DESC
    ) = 1

),

typed AS (

    SELECT
        m.BATCH_ID,

        TRY_TO_DATE(
            s.SNAPSHOT_DATE, 'YYYY-MM-DD'
        ) AS SNAPSHOT_DATE,

        UPPER(TRIM(s.SNAPSHOT_TYPE))
            AS SNAPSHOT_TYPE,

        COALESCE(
            a.NEW_SYMBOL,
            UPPER(TRIM(s.SYMBOL))
        ) AS SYMBOL,

        UPPER(TRIM(s.SYMBOL))
            AS SOURCE_SYMBOL,

        NULLIF(TRIM(s.COMPANY_NAME), '')
            AS COMPANY_NAME,

        NULLIF(UPPER(TRIM(s.ISIN)), '')
            AS ISIN,

        NULLIF(TRIM(s.NSE_INDUSTRY), '')
            AS NSE_INDUSTRY,

        COALESCE(
            NULLIF(UPPER(TRIM(s.SECTOR_CODE)), ''),
            map.SECTOR_CODE,
            'UNMAPPED'
        ) AS SECTOR_CODE,

        TRY_TO_BOOLEAN(s.IS_INDEX_MEMBER)
            AS IS_INDEX_MEMBER,

        s.SOURCE_SYSTEM,
        s.SOURCE_FILE,
        s.FILE_ROW_NUMBER,

        m.REGISTERED_AT AS FILE_REGISTERED_AT

    FROM RAW.COMPANY_LANDING_STREAM s

    LEFT JOIN manifest m
        ON m.FILE_NAME =
           SPLIT_PART(s.SOURCE_FILE, '/', -1)

    LEFT JOIN CLEAN.SYMBOL_ALIAS a
        ON a.OLD_SYMBOL =
           UPPER(TRIM(s.SYMBOL))

    LEFT JOIN CLEAN.INDUSTRY_SECTOR_MAP map
        ON map.INDUSTRY_KEY =
           UPPER(
               REGEXP_REPLACE(
                   s.NSE_INDUSTRY,
                   '[^A-Za-z]',
                   ''
               )
           )

    WHERE s.METADATA$ACTION = 'INSERT'

),

validated AS (

    SELECT
        t.*,

        NULLIF(
            ARRAY_TO_STRING(
                ARRAY_CONSTRUCT_COMPACT(

                    IFF(
                        t.SNAPSHOT_DATE IS NULL,
                        'INVALID_SNAPSHOT_DATE',
                        NULL
                    ),

                    IFF(
                        t.SYMBOL IS NULL
                        OR t.SYMBOL = '',
                        'MISSING_SYMBOL',
                        NULL
                    ),

                    IFF(
                        t.BATCH_ID IS NULL,
                        'FILE_NOT_IN_MANIFEST',
                        NULL
                    ),

                    IFF(
                        t.SNAPSHOT_TYPE IS NULL
                        OR t.SNAPSHOT_TYPE NOT IN (
                            'SEED',
                            'FULL_INDEX_LIST',
                            'DELTA'
                        ),
                        'INVALID_SNAPSHOT_TYPE',
                        NULL
                    ),

                    IFF(
                        t.IS_INDEX_MEMBER IS NULL,
                        'INVALID_IS_INDEX_MEMBER',
                        NULL
                    ),

                    IFF(
                        ds.SECTOR_CODE IS NULL,
                        'UNKNOWN_SECTOR_CODE',
                        NULL
                    )

                ),
                ';'
            ),
            ''
        ) AS REJECT_REASON

    FROM typed t

    LEFT JOIN CLEAN.DIM_SECTOR ds
        ON ds.SECTOR_CODE = t.SECTOR_CODE

)

SELECT
    v.BATCH_ID,
    v.SNAPSHOT_DATE,
    v.SNAPSHOT_TYPE,
    v.SYMBOL,
    v.SOURCE_SYMBOL,
    v.COMPANY_NAME,
    v.ISIN,
    v.NSE_INDUSTRY,
    v.SECTOR_CODE,
    v.IS_INDEX_MEMBER,
    v.REJECT_REASON,
    v.SOURCE_SYSTEM,
    v.SOURCE_FILE,
    v.FILE_ROW_NUMBER,
    v.FILE_REGISTERED_AT,

    CURRENT_TIMESTAMP() AS STAGED_AT,

    IFF(
        v.REJECT_REASON IS NULL,
        NULL,
        CURRENT_TIMESTAMP()
    ) AS MERGED_AT

FROM validated v;


-- Store rejected records in quarantine table

INSERT INTO UTIL.DQ_REJECTED_ROWS (
    BATCH_ID,
    SOURCE_TABLE,
    SOURCE_FILE,
    FILE_ROW_NUMBER,
    REJECT_REASON,
    RECORD,
    REJECTED_AT
)

SELECT
    BATCH_ID,
    'RAW.COMPANY_LANDING',
    SOURCE_FILE,
    FILE_ROW_NUMBER,
    REJECT_REASON,

    OBJECT_CONSTRUCT_KEEP_NULL(
        'SNAPSHOT_DATE', SNAPSHOT_DATE,
        'SNAPSHOT_TYPE', SNAPSHOT_TYPE,
        'SYMBOL', SYMBOL,
        'COMPANY_NAME', COMPANY_NAME,
        'ISIN', ISIN,
        'NSE_INDUSTRY', NSE_INDUSTRY,
        'SECTOR_CODE', SECTOR_CODE,
        'IS_INDEX_MEMBER', IS_INDEX_MEMBER
    ),

    CURRENT_TIMESTAMP()

FROM CLEAN.STG_COMPANY
WHERE REJECT_REASON IS NOT NULL;

COMMIT;




USE DATABASE NIFTY50_DB;

SELECT

    (SELECT COUNT(*)
     FROM RAW.COMPANY_LANDING)
        AS RAW_RECORDS,

    (SELECT COUNT(*)
     FROM CLEAN.STG_COMPANY)
        AS STAGED_RECORDS,

    (SELECT COUNT(*)
     FROM CLEAN.STG_COMPANY
     WHERE REJECT_REASON IS NULL
       AND MERGED_AT IS NULL)
        AS VALID_RECORDS,

    (SELECT COUNT(*)
     FROM CLEAN.STG_COMPANY
     WHERE REJECT_REASON IS NOT NULL)
        AS REJECTED_RECORDS,

    (SELECT COUNT(*)
     FROM RAW.COMPANY_LANDING_STREAM)
        AS REMAINING_CDC_RECORDS,

    (SELECT COUNT(*)
     FROM UTIL.DQ_REJECTED_ROWS
     WHERE SOURCE_TABLE = 'RAW.COMPANY_LANDING')
        AS QUARANTINED_RECORDS,

    (SELECT COUNT(*)
     FROM CLEAN.DIM_COMPANY)
        AS DIM_COMPANY_RECORDS;