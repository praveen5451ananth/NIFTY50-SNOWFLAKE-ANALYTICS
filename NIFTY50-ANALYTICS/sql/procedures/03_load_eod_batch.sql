USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;

CREATE OR REPLACE PROCEDURE UTIL.SP_LOAD_EOD_BATCH(
    RUN_ID VARCHAR,
    BATCH_ID VARCHAR,
    MAX_FILES NUMBER
)

RETURNS VARIANT

LANGUAGE PYTHON

RUNTIME_VERSION = '3.12'

PACKAGES = ('snowflake-snowpark-python')

HANDLER = 'main'

EXECUTE AS OWNER

AS
$$

import json
import re


def main(session, run_id, batch_id, max_files):

    # =================================================
    # 1. VALIDATE BATCH
    # =================================================

    batch = session.sql("""

        SELECT COUNT(*)
        FROM NIFTY50_DB.UTIL.BATCH_AUDIT
        WHERE RUN_ID = ?
        AND BATCH_ID = ?
        AND BATCH_TYPE = 'EOD'
        AND BATCH_STATUS = 'RUNNING'

    """, params=[run_id, batch_id]).collect()[0][0]

    if batch != 1:

        raise ValueError("Invalid or inactive batch")


    # =================================================
    # 2. DETECT PENDING FILES
    # =================================================

    result = session.call(

        "NIFTY50_DB.UTIL.SP_DETECT_EOD_FILES",

        max_files

    )

    if isinstance(result, str):

        result = json.loads(result)

    files = result["selected_files"]


    # =================================================
    # 3. HANDLE NO NEW FILES
    # =================================================

    if not files:

        session.sql("BEGIN TRANSACTION").collect()

        try:

            session.sql("""

                UPDATE NIFTY50_DB.UTIL.BATCH_AUDIT

                SET BATCH_STATUS = 'NO_DATA',
                    END_TIME = CURRENT_TIMESTAMP(),
                    FILE_COUNT = 0,
                    ROWS_LOADED = 0,
                    ROWS_PROCESSED = 0

                WHERE BATCH_ID = ?
                AND RUN_ID = ?

            """, params=[batch_id, run_id]).collect()


            session.sql("""

                UPDATE NIFTY50_DB.UTIL.PIPELINE_RUN

                SET RUN_STATUS = 'NO_DATA',
                    END_TIME = CURRENT_TIMESTAMP()

                WHERE RUN_ID = ?

            """, params=[run_id]).collect()

            session.sql("COMMIT").collect()

        except Exception:

            session.sql("ROLLBACK").collect()

            raise


        return {

            "status": "NO_DATA",

            "run_id": run_id,

            "batch_id": batch_id,

            "files_loaded": 0,

            "rows_loaded": 0,

            "message": "No new EOD files available"

        }


    # =================================================
    # 4. INITIALIZE BATCH COUNTERS
    # =================================================

    total_rows = 0

    loaded_files = []

    session.sql("BEGIN TRANSACTION").collect()


    try:

        for file in files:

            file_name = file["file_name"]

            stage_path = file["stage_path"]

            file_size = file["file_size_bytes"]


            # Accept safe, root-level CSV filenames

            if not re.fullmatch(
                r"[A-Za-z0-9_.-]+[.]csv",
                file_name,
                re.IGNORECASE
            ):

                raise ValueError(
                    "Unsupported filename: " + file_name
                )

            if stage_path.lower() != (
                "nifty_int_stage/" + file_name
            ).lower():

                raise ValueError(
                    "Only root-level stage files supported"
                )


            # =========================================
            # 5. REGISTER FILE MANIFEST
            # =========================================

            session.sql("""

                INSERT INTO
                NIFTY50_DB.UTIL.FILE_MANIFEST (

                    FILE_NAME,
                    FILE_PATH,
                    STAGE_PATH,
                    FILE_TYPE,
                    SOURCE_SYSTEM,
                    FILE_SIZE_BYTES,
                    BATCH_ID,
                    FILE_STATUS,
                    REGISTERED_AT

                )

                VALUES (

                    ?, ?, ?,
                    'EOD',
                    'INCREMENTAL_CSV',
                    ?, ?,
                    'REGISTERED',
                    CURRENT_TIMESTAMP()

                )

            """, params=[

                file_name,

                stage_path,

                stage_path,

                file_size,

                batch_id

            ]).collect()


            # =========================================
            # 6. COPY FILE INTO RAW TABLE
            # =========================================

            copy_sql = f"""

                COPY INTO NIFTY50_DB.RAW.EOD_LANDING (

                    TRADE_DATE,
                    SYMBOL,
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
                    RECORD_ACTION,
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
                        t.$10,
                        t.$11,
                        t.$12,
                        t.$13,
                        t.$14,
                        t.$15,

                        'UPSERT',

                        'INCREMENTAL_CSV',

                        METADATA$FILENAME,

                        METADATA$FILE_ROW_NUMBER

                    FROM
                    @NIFTY50_DB.RAW.NIFTY_INT_STAGE t

                )

                FILES = ('{file_name}')

                FILE_FORMAT = (

                    FORMAT_NAME =
                    'NIFTY50_DB.RAW.FF_LANDING_CSV'

                )

                ON_ERROR = 'ABORT_STATEMENT'

                FORCE = FALSE

            """

            copy_result = session.sql(
                copy_sql
            ).collect()


            # =========================================
            # 7. VALIDATE COPY RESULTS
            # =========================================

            rows_loaded = 0

            if not copy_result:

                raise ValueError(
                    "No COPY result for " + file_name
                )

            for row in copy_result:

                details = {

                    str(k).upper(): v

                    for k, v in row.as_dict().items()

                }

                if details.get("STATUS") != "LOADED":

                    raise ValueError(
                        "COPY did not load " + file_name
                        + ": " + str(details)
                    )

                rows_loaded += int(
                    details.get("ROWS_LOADED", 0)
                )

            if rows_loaded == 0:

                raise ValueError(
                    "Empty file: " + file_name
                )


            # =========================================
            # 8. UPDATE FILE MANIFEST
            # =========================================

            session.sql("""

                UPDATE NIFTY50_DB.UTIL.FILE_MANIFEST

                SET FILE_STATUS = 'LOADED',

                    ROWS_LOADED = ?,

                    ROW_COUNT = ?,

                    LOADED_AT = CURRENT_TIMESTAMP()

                WHERE FILE_NAME = ?

                AND BATCH_ID = ?

                AND FILE_STATUS = 'REGISTERED'

            """, params=[

                rows_loaded,

                rows_loaded,

                file_name,

                batch_id

            ]).collect()


            total_rows += rows_loaded

            loaded_files.append({

                "file_name": file_name,

                "rows_loaded": rows_loaded

            })


        # =============================================
        # 9. UPDATE BATCH AUDIT
        # =============================================

        session.sql("""

            UPDATE NIFTY50_DB.UTIL.BATCH_AUDIT

            SET FILE_COUNT = ?,

                ROWS_LOADED = ?,

                BATCH_STATUS = 'RAW_LOADED'

            WHERE BATCH_ID = ?

            AND RUN_ID = ?

        """, params=[

            len(loaded_files),

            total_rows,

            batch_id,

            run_id

        ]).collect()


        session.sql("COMMIT").collect()


        return {

            "status": "RAW_LOADED",

            "run_id": run_id,

            "batch_id": batch_id,

            "files_loaded": len(loaded_files),

            "rows_loaded": total_rows,

            "files": loaded_files

        }


    except Exception as error:

        session.sql("ROLLBACK").collect()

        error_message = str(error)[:5000]


        # =============================================
        # 10. FAILURE AUDIT
        # =============================================

        session.sql("BEGIN TRANSACTION").collect()

        try:

            session.sql("""

                UPDATE NIFTY50_DB.UTIL.BATCH_AUDIT

                SET BATCH_STATUS = 'FAILED',

                    END_TIME = CURRENT_TIMESTAMP(),

                    ERROR_MESSAGE = ?

                WHERE BATCH_ID = ?

                AND RUN_ID = ?

            """, params=[

                error_message,

                batch_id,

                run_id

            ]).collect()


            session.sql("""

                UPDATE NIFTY50_DB.UTIL.PIPELINE_RUN

                SET RUN_STATUS = 'FAILED',

                    END_TIME = CURRENT_TIMESTAMP(),

                    ERROR_MESSAGE = ?

                WHERE RUN_ID = ?

            """, params=[

                error_message,

                run_id

            ]).collect()

            session.sql("COMMIT").collect()

        except Exception:

            session.sql("ROLLBACK").collect()

            raise

        raise

$$;