-- ============================================================
-- DML 11 | CDC STREAM CONSUMPTION
-- RAW.EOD_LANDING_STREAM -> CLEAN.STG_EOD
-- ============================================================

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;
USE SCHEMA CLEAN;

BEGIN TRANSACTION;

-- Remove previously processed staging records

DELETE FROM CLEAN.STG_EOD
WHERE MERGED_AT IS NOT NULL;


-- Consume incremental records from RAW stream

INSERT INTO CLEAN.STG_EOD (
    BATCH_ID,
    TRADE_DATE,
    SYMBOL,
    SOURCE_SYMBOL,
    SERIES,
    PREV_CLOSE,
    OPEN_PRICE,
    HIGH_PRICE,
    LOW_PRICE,
    LAST_PRICE,
    CLOSE_PRICE,
    VWAP,
    VOLUME,
    TURNOVER_INR,
    TRADES,
    DELIVERABLE_VOLUME,
    DELIVERABLE_PCT,
    DAILY_RETURN,
    RETURN_QUALITY,
    RECORD_ACTION,
    ROW_HASH,
    DUPLICATE_COUNT,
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
    WHERE FILE_TYPE = 'EOD'

    QUALIFY ROW_NUMBER() OVER (
        PARTITION BY FILE_NAME
        ORDER BY REGISTERED_AT DESC
    ) = 1

),

src AS (

    SELECT
        s.*,
        SPLIT_PART(s.SOURCE_FILE, '/', -1)
            AS FILE_NAME_ONLY
    FROM RAW.EOD_LANDING_STREAM s
    WHERE s.METADATA$ACTION = 'INSERT'

),

typed AS (

    SELECT
        m.BATCH_ID,

        TRY_TO_DATE(
            src.TRADE_DATE, 'YYYY-MM-DD'
        ) AS TRADE_DATE,

        COALESCE(
            a.NEW_SYMBOL,
            UPPER(TRIM(src.SYMBOL))
        ) AS SYMBOL,

        UPPER(TRIM(src.SYMBOL)) AS SOURCE_SYMBOL,

        UPPER(TRIM(src.SERIES)) AS SERIES,

        TRY_TO_DECIMAL(src.PREV_CLOSE, 18, 4)
            AS PREV_CLOSE,

        TRY_TO_DECIMAL(src.OPEN_PRICE, 18, 4)
            AS OPEN_PRICE,

        TRY_TO_DECIMAL(src.HIGH_PRICE, 18, 4)
            AS HIGH_PRICE,

        TRY_TO_DECIMAL(src.LOW_PRICE, 18, 4)
            AS LOW_PRICE,

        TRY_TO_DECIMAL(src.LAST_PRICE, 18, 4)
            AS LAST_PRICE,

        TRY_TO_DECIMAL(src.CLOSE_PRICE, 18, 4)
            AS CLOSE_PRICE,

        TRY_TO_DECIMAL(src.VWAP, 18, 4)
            AS VWAP,

        ROUND(TRY_TO_DECIMAL(src.VOLUME, 38, 2))
            AS VOLUME,

        -- Normalize original Kaggle turnover only

        CAST(
            TRY_TO_DOUBLE(src.TURNOVER_INR) *
            CASE
                WHEN src.SOURCE_SYSTEM = 'KAGGLE'
                 AND src.FILE_NAME_ONLY = 'NIFTY50_all.csv'
                THEN 0.00001
                ELSE 1
            END
            AS NUMBER(38, 2)
        ) AS TURNOVER_INR,

        ROUND(TRY_TO_DECIMAL(src.TRADES, 38, 2))
            AS TRADES,

        ROUND(
            TRY_TO_DECIMAL(src.DELIVERABLE_VOLUME, 38, 2)
        ) AS DELIVERABLE_VOLUME,

        -- Convert original Kaggle fraction to percentage

        CAST(
            TRY_TO_DOUBLE(src.DELIVERABLE_PCT) *
            CASE
                WHEN src.SOURCE_SYSTEM = 'KAGGLE'
                 AND src.FILE_NAME_ONLY = 'NIFTY50_all.csv'
                THEN 100
                ELSE 1
            END
            AS NUMBER(9, 4)
        ) AS DELIVERABLE_PCT,

        COALESCE(
            UPPER(TRIM(src.RECORD_ACTION)),
            'UPSERT'
        ) AS RECORD_ACTION,

        src.SOURCE_SYSTEM,
        src.SOURCE_FILE,
        src.FILE_ROW_NUMBER,

        m.REGISTERED_AT AS FILE_REGISTERED_AT

    FROM src

    LEFT JOIN manifest m
        ON m.FILE_NAME = src.FILE_NAME_ONLY

    LEFT JOIN CLEAN.SYMBOL_ALIAS a
        ON a.OLD_SYMBOL = UPPER(TRIM(src.SYMBOL))

    WHERE COALESCE(
        UPPER(TRIM(src.SERIES)), 'EQ'
    ) = 'EQ'

),

validated AS (

    SELECT
        t.*,

        IFF(
            t.PREV_CLOSE > 0
            AND t.CLOSE_PRICE > 0,

            t.CLOSE_PRICE::FLOAT /
            NULLIF(t.PREV_CLOSE::FLOAT, 0) - 1,

            NULL
        ) AS DAILY_RETURN,

        NULLIF(
            ARRAY_TO_STRING(
                ARRAY_CONSTRUCT_COMPACT(

                    IFF(
                        t.TRADE_DATE IS NULL,
                        'INVALID_TRADE_DATE', NULL
                    ),

                    IFF(
                        t.SYMBOL IS NULL OR t.SYMBOL = '',
                        'MISSING_SYMBOL', NULL
                    ),

                    IFF(
                        t.BATCH_ID IS NULL,
                        'FILE_NOT_IN_MANIFEST', NULL
                    ),

                    IFF(
                        t.RECORD_ACTION NOT IN ('UPSERT', 'DELETE'),
                        'INVALID_RECORD_ACTION', NULL
                    ),

                    IFF(
                        t.RECORD_ACTION = 'UPSERT'
                        AND COALESCE(t.CLOSE_PRICE, 0) <= 0,
                        'INVALID_CLOSE_PRICE', NULL
                    ),

                    IFF(
                        t.RECORD_ACTION = 'UPSERT'
                        AND t.HIGH_PRICE < t.LOW_PRICE,
                        'HIGH_BELOW_LOW', NULL
                    ),

                    IFF(
                        t.RECORD_ACTION = 'UPSERT'
                        AND t.HIGH_PRICE IS NOT NULL
                        AND t.LOW_PRICE IS NOT NULL
                        AND (
                            t.CLOSE_PRICE > t.HIGH_PRICE * 1.001
                            OR t.CLOSE_PRICE < t.LOW_PRICE * 0.999
                        ),
                        'CLOSE_OUTSIDE_DAY_RANGE', NULL
                    ),

                    IFF(
                        t.VOLUME < 0 OR t.TURNOVER_INR < 0,
                        'NEGATIVE_VOLUME_OR_TURNOVER', NULL
                    )

                ), ';'
            ), ''
        ) AS REJECT_REASON,

        COUNT(*) OVER (
            PARTITION BY t.TRADE_DATE, t.SYMBOL
        ) AS DUPLICATE_COUNT

    FROM typed t

)

SELECT
    v.BATCH_ID,
    v.TRADE_DATE,
    v.SYMBOL,
    v.SOURCE_SYMBOL,
    v.SERIES,
    v.PREV_CLOSE,
    v.OPEN_PRICE,
    v.HIGH_PRICE,
    v.LOW_PRICE,
    v.LAST_PRICE,
    v.CLOSE_PRICE,
    v.VWAP,
    v.VOLUME,
    v.TURNOVER_INR,
    v.TRADES,
    v.DELIVERABLE_VOLUME,
    v.DELIVERABLE_PCT,
    v.DAILY_RETURN,

    CASE
        WHEN v.DAILY_RETURN IS NULL THEN 'MISSING'
        WHEN ABS(v.DAILY_RETURN) > 0.50 THEN 'SUSPECT'
        ELSE 'OK'
    END AS RETURN_QUALITY,

    v.RECORD_ACTION,

    -- Generate hash for incremental change detection

    SHA2(
        CONCAT_WS('|',
            NVL(v.SERIES, '~'),
            NVL(TO_VARCHAR(v.PREV_CLOSE), '~'),
            NVL(TO_VARCHAR(v.OPEN_PRICE), '~'),
            NVL(TO_VARCHAR(v.HIGH_PRICE), '~'),
            NVL(TO_VARCHAR(v.LOW_PRICE), '~'),
            NVL(TO_VARCHAR(v.LAST_PRICE), '~'),
            NVL(TO_VARCHAR(v.CLOSE_PRICE), '~'),
            NVL(TO_VARCHAR(v.VWAP), '~'),
            NVL(TO_VARCHAR(v.VOLUME), '~'),
            NVL(TO_VARCHAR(v.TURNOVER_INR), '~'),
            NVL(TO_VARCHAR(v.TRADES), '~'),
            NVL(TO_VARCHAR(v.DELIVERABLE_VOLUME), '~'),
            NVL(TO_VARCHAR(v.DELIVERABLE_PCT), '~')
        ), 256
    ) AS ROW_HASH,

    v.DUPLICATE_COUNT,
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

FROM validated v

-- Keep latest valid record for each business key

QUALIFY v.REJECT_REASON IS NOT NULL

OR ROW_NUMBER() OVER (

    PARTITION BY
        v.TRADE_DATE,
        v.SYMBOL,
        (v.REJECT_REASON IS NULL)

    ORDER BY
        v.FILE_REGISTERED_AT DESC NULLS LAST,
        v.SOURCE_FILE DESC,
        v.FILE_ROW_NUMBER DESC

) = 1;


-- Store rejected records for investigation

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
    'RAW.EOD_LANDING',
    SOURCE_FILE,
    FILE_ROW_NUMBER,
    REJECT_REASON,

    OBJECT_CONSTRUCT_KEEP_NULL(
        'TRADE_DATE', TRADE_DATE,
        'SYMBOL', SYMBOL,
        'SERIES', SERIES,
        'PREV_CLOSE', PREV_CLOSE,
        'OPEN', OPEN_PRICE,
        'HIGH', HIGH_PRICE,
        'LOW', LOW_PRICE,
        'CLOSE', CLOSE_PRICE,
        'VOLUME', VOLUME,
        'RECORD_ACTION', RECORD_ACTION
    ),

    CURRENT_TIMESTAMP()

FROM CLEAN.STG_EOD
WHERE REJECT_REASON IS NOT NULL;


COMMIT;