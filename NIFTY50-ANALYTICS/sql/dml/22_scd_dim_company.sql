-- =============================================================================
-- PROJECT : NIFTY 50 STOCK MARKET ANALYTICS
-- FILE    : 22_scd_dim_company.sql
-- PURPOSE : Company dimension incremental processing
-- METHOD  : SCD TYPE 1 + SCD TYPE 2 + CDC
-- =============================================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;

EXECUTE IMMEDIATE $$
BEGIN

BEGIN TRANSACTION;

-- =============================================================================
-- 1. CLEAR PREVIOUS CHANGESET
-- =============================================================================

DELETE FROM CLEAN.STG_COMPANY_CHANGESET;

-- =============================================================================
-- 2. IDENTIFY COMPANY CHANGES
-- =============================================================================

INSERT INTO CLEAN.STG_COMPANY_CHANGESET (
    BATCH_ID,
    SNAPSHOT_DATE,
    SNAPSHOT_TYPE,
    SYMBOL,
    NEW_COMPANY_NAME,
    NEW_ISIN,
    NEW_NSE_INDUSTRY,
    NEW_SECTOR_CODE,
    NEW_IS_INDEX_MEMBER,
    NEW_SCD2_HASH,
    CURRENT_SK,
    CURRENT_VERSION,
    CURRENT_EFFECTIVE_FROM,
    OLD_SCD2_HASH,
    TYPE1_DIFF,
    SCD_ACTION,
    SOURCE_SYSTEM
)

WITH snap AS (

    SELECT MIN(SNAPSHOT_DATE) AS SNAPSHOT_DATE
    FROM CLEAN.STG_COMPANY
    WHERE MERGED_AT IS NULL
      AND REJECT_REASON IS NULL

),

incoming AS (

    SELECT s.*

    FROM CLEAN.STG_COMPANY s

    JOIN snap
        ON s.SNAPSHOT_DATE = snap.SNAPSHOT_DATE

    WHERE s.MERGED_AT IS NULL
      AND s.REJECT_REASON IS NULL

    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY s.SYMBOL
        ORDER BY
            s.FILE_REGISTERED_AT DESC NULLS LAST,
            s.FILE_ROW_NUMBER DESC
    ) = 1

),

-- =============================================================================
-- 3. RESOLVE EXISTING AND INCOMING VALUES
-- =============================================================================

resolved AS (

    SELECT
        i.BATCH_ID,
        i.SNAPSHOT_DATE,
        i.SNAPSHOT_TYPE,
        i.SYMBOL,

        COALESCE(
            i.COMPANY_NAME,
            cur.COMPANY_NAME
        ) AS NEW_COMPANY_NAME,

        COALESCE(
            i.ISIN,
            cur.ISIN
        ) AS NEW_ISIN,

        COALESCE(
            i.NSE_INDUSTRY,
            cur.NSE_INDUSTRY
        ) AS NEW_NSE_INDUSTRY,

        i.SECTOR_CODE AS NEW_SECTOR_CODE,

        i.IS_INDEX_MEMBER AS NEW_IS_INDEX_MEMBER,

        SHA2(
            i.SECTOR_CODE || '|' ||
            IFF(i.IS_INDEX_MEMBER, 'Y', 'N'),
            256
        ) AS NEW_SCD2_HASH,

        cur.COMPANY_SK AS CURRENT_SK,

        cur.VERSION_NUMBER AS CURRENT_VERSION,

        cur.EFFECTIVE_FROM AS CURRENT_EFFECTIVE_FROM,

        cur.SCD2_HASH AS OLD_SCD2_HASH,

        cur.COMPANY_SK IS NOT NULL AND (

            NOT EQUAL_NULL(
                cur.COMPANY_NAME,
                COALESCE(i.COMPANY_NAME, cur.COMPANY_NAME)
            )

            OR NOT EQUAL_NULL(
                cur.ISIN,
                COALESCE(i.ISIN, cur.ISIN)
            )

            OR NOT EQUAL_NULL(
                cur.NSE_INDUSTRY,
                COALESCE(i.NSE_INDUSTRY, cur.NSE_INDUSTRY)
            )

        ) AS TYPE1_DIFF,

        i.SOURCE_SYSTEM

    FROM incoming i

    LEFT JOIN CLEAN.DIM_COMPANY cur
        ON cur.SYMBOL = i.SYMBOL
       AND cur.IS_CURRENT = TRUE

)

-- =============================================================================
-- 4. CLASSIFY SCD ACTION
-- =============================================================================

SELECT
    r.BATCH_ID,
    r.SNAPSHOT_DATE,
    r.SNAPSHOT_TYPE,
    r.SYMBOL,
    r.NEW_COMPANY_NAME,
    r.NEW_ISIN,
    r.NEW_NSE_INDUSTRY,
    r.NEW_SECTOR_CODE,
    r.NEW_IS_INDEX_MEMBER,
    r.NEW_SCD2_HASH,
    r.CURRENT_SK,
    r.CURRENT_VERSION,
    r.CURRENT_EFFECTIVE_FROM,
    r.OLD_SCD2_HASH,
    r.TYPE1_DIFF,

    CASE

        WHEN r.CURRENT_SK IS NULL
            THEN 'NEW'

        WHEN r.SNAPSHOT_DATE < r.CURRENT_EFFECTIVE_FROM
            THEN 'OUT_OF_ORDER'

        WHEN r.OLD_SCD2_HASH IS DISTINCT FROM r.NEW_SCD2_HASH
         AND r.SNAPSHOT_DATE = r.CURRENT_EFFECTIVE_FROM
            THEN 'OUT_OF_ORDER'

        WHEN r.OLD_SCD2_HASH IS DISTINCT FROM r.NEW_SCD2_HASH
            THEN 'TYPE2_CHANGE'

        WHEN r.TYPE1_DIFF
            THEN 'TYPE1_CHANGE'

        ELSE 'NO_CHANGE'

    END AS SCD_ACTION,

    r.SOURCE_SYSTEM

FROM resolved r;

-- =============================================================================
-- 5. SCD TYPE 1 - OVERWRITE NON-HISTORICAL ATTRIBUTES
-- =============================================================================

UPDATE CLEAN.DIM_COMPANY d

SET
    COMPANY_NAME = c.NEW_COMPANY_NAME,
    ISIN = c.NEW_ISIN,
    NSE_INDUSTRY = c.NEW_NSE_INDUSTRY,
    LAST_BATCH_ID = c.BATCH_ID,
    UPDATED_AT = CURRENT_TIMESTAMP()

FROM CLEAN.STG_COMPANY_CHANGESET c

WHERE d.SYMBOL = c.SYMBOL
  AND c.TYPE1_DIFF = TRUE
  AND c.SCD_ACTION <> 'OUT_OF_ORDER';

-- =============================================================================
-- 6. SCD TYPE 2 - CLOSE EXISTING CURRENT VERSION
-- =============================================================================

UPDATE CLEAN.DIM_COMPANY d

SET
    EFFECTIVE_TO = DATEADD(
        DAY,
        -1,
        c.SNAPSHOT_DATE
    ),

    IS_CURRENT = FALSE,
    LAST_BATCH_ID = c.BATCH_ID,
    UPDATED_AT = CURRENT_TIMESTAMP()

FROM CLEAN.STG_COMPANY_CHANGESET c

WHERE d.COMPANY_SK = c.CURRENT_SK
  AND d.IS_CURRENT = TRUE
  AND c.SCD_ACTION = 'TYPE2_CHANGE';

-- =============================================================================
-- 7. INSERT NEW COMPANIES AND NEW SCD TYPE 2 VERSIONS
-- =============================================================================

INSERT INTO CLEAN.DIM_COMPANY (
    SYMBOL,
    COMPANY_NAME,
    ISIN,
    NSE_INDUSTRY,
    SECTOR_CODE,
    IS_INDEX_MEMBER,
    EFFECTIVE_FROM,
    EFFECTIVE_TO,
    IS_CURRENT,
    VERSION_NUMBER,
    SCD2_HASH,
    SOURCE_SYSTEM,
    FIRST_BATCH_ID,
    LAST_BATCH_ID,
    CREATED_AT,
    UPDATED_AT
)

SELECT
    c.SYMBOL,
    c.NEW_COMPANY_NAME,
    c.NEW_ISIN,
    c.NEW_NSE_INDUSTRY,
    c.NEW_SECTOR_CODE,
    c.NEW_IS_INDEX_MEMBER,

    c.SNAPSHOT_DATE AS EFFECTIVE_FROM,

    '9999-12-31'::DATE AS EFFECTIVE_TO,

    TRUE AS IS_CURRENT,

    CASE
        WHEN c.SCD_ACTION = 'NEW'
            THEN 1
        ELSE c.CURRENT_VERSION + 1
    END AS VERSION_NUMBER,

    c.NEW_SCD2_HASH,
    c.SOURCE_SYSTEM,
    c.BATCH_ID,
    c.BATCH_ID,
    CURRENT_TIMESTAMP(),
    CURRENT_TIMESTAMP()

FROM CLEAN.STG_COMPANY_CHANGESET c

WHERE c.SCD_ACTION IN (
    'NEW',
    'TYPE2_CHANGE'
);

-- =============================================================================
-- 8. RECORD CDC CHANGE HISTORY
-- =============================================================================

INSERT INTO UTIL.CDC_CHANGE_LOG (
    BATCH_ID,
    TABLE_NAME,
    BUSINESS_KEY,
    CHANGE_TYPE,
    OLD_HASH,
    NEW_HASH,
    CHANGE_DETAILS,
    CHANGED_AT
)

SELECT
    c.BATCH_ID,
    'CLEAN.DIM_COMPANY',
    c.SYMBOL,
    c.SCD_ACTION,
    c.OLD_SCD2_HASH,
    c.NEW_SCD2_HASH,

    OBJECT_CONSTRUCT_KEEP_NULL(
        'snapshot_date', c.SNAPSHOT_DATE,
        'snapshot_type', c.SNAPSHOT_TYPE,
        'company_name', c.NEW_COMPANY_NAME,
        'sector_code', c.NEW_SECTOR_CODE,
        'is_index_member', c.NEW_IS_INDEX_MEMBER,
        'type1_diff', c.TYPE1_DIFF,
        'previous_version', c.CURRENT_VERSION
    ),

    CURRENT_TIMESTAMP()

FROM CLEAN.STG_COMPANY_CHANGESET c

WHERE c.SCD_ACTION <> 'NO_CHANGE';

-- =============================================================================
-- 9. QUARANTINE OUT-OF-ORDER CHANGES
-- =============================================================================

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
    s.BATCH_ID,
    'CLEAN.STG_COMPANY',
    s.SOURCE_FILE,
    s.FILE_ROW_NUMBER,
    'OUT_OF_ORDER_SCD_CHANGE',

    OBJECT_CONSTRUCT_KEEP_NULL(
        'symbol', s.SYMBOL,
        'snapshot_date', s.SNAPSHOT_DATE,
        'sector_code', s.SECTOR_CODE,
        'is_index_member', s.IS_INDEX_MEMBER
    ),

    CURRENT_TIMESTAMP()

FROM CLEAN.STG_COMPANY s

JOIN CLEAN.STG_COMPANY_CHANGESET c
    ON s.SYMBOL = c.SYMBOL
   AND s.SNAPSHOT_DATE = c.SNAPSHOT_DATE

WHERE c.SCD_ACTION = 'OUT_OF_ORDER'
  AND s.MERGED_AT IS NULL
  AND s.REJECT_REASON IS NULL;

UPDATE CLEAN.STG_COMPANY s

SET
    REJECT_REASON = 'OUT_OF_ORDER_SCD_CHANGE',
    MERGED_AT = CURRENT_TIMESTAMP()

FROM CLEAN.STG_COMPANY_CHANGESET c

WHERE s.SYMBOL = c.SYMBOL
  AND s.SNAPSHOT_DATE = c.SNAPSHOT_DATE
  AND c.SCD_ACTION = 'OUT_OF_ORDER'
  AND s.MERGED_AT IS NULL
  AND s.REJECT_REASON IS NULL;

-- =============================================================================
-- 10. MARK SUCCESSFULLY PROCESSED STAGING RECORDS
-- =============================================================================

UPDATE CLEAN.STG_COMPANY

SET MERGED_AT = CURRENT_TIMESTAMP()

WHERE MERGED_AT IS NULL
  AND REJECT_REASON IS NULL

  AND SNAPSHOT_DATE = (
      SELECT MIN(SNAPSHOT_DATE)
      FROM CLEAN.STG_COMPANY_CHANGESET
  );

-- =============================================================================
-- 11. COMMIT TRANSACTION
-- =============================================================================

COMMIT;

RETURN 'COMPANY SCD PROCESSING SUCCESSFUL';

EXCEPTION

    WHEN OTHER THEN
        ROLLBACK;
        RAISE;

END;
$$;

-- =============================================================================
-- 12. DISPLAY SCD ACTION SUMMARY
-- =============================================================================

SELECT
    SCD_ACTION,
    COUNT(*) AS RECORD_COUNT
FROM CLEAN.STG_COMPANY_CHANGESET
GROUP BY SCD_ACTION;

-- =============================================================================
-- END OF DML 22
-- =============================================================================