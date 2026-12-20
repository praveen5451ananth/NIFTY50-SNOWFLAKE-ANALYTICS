USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;

CREATE OR REPLACE PROCEDURE UTIL.SP_DETECT_EOD_FILES(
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

def main(session, max_files):

    if max_files is None or max_files < 1:
        raise ValueError("MAX_FILES must be positive")

    # 1. List files available in internal stage

    stage_files = session.sql("""

        LIST @NIFTY50_DB.RAW.NIFTY_INT_STAGE

    """).collect()


    # 2. Get previously loaded files

    manifest_rows = session.sql("""

        SELECT DISTINCT FILE_NAME

        FROM NIFTY50_DB.UTIL.FILE_MANIFEST

        WHERE FILE_TYPE = 'EOD'

        AND FILE_STATUS = 'LOADED'

    """).collect()


    loaded_files = {

        str(row[0]).split("/")[-1]

        for row in manifest_rows

    }


    # 3. Initialize file collections

    pending_files = []

    skipped_files = []

    unsupported_files = []


    # 4. Compare stage files with manifest

    for row in stage_files:

        stage_path = str(row[0])

        file_name = stage_path.split("/")[-1]

        file_size = int(row[1])

        checksum = str(row[2])


        # Accept CSV files only

        if not file_name.lower().endswith(".csv"):

            unsupported_files.append(file_name)

            continue


        # Skip previously loaded files

        if file_name in loaded_files:

            skipped_files.append(file_name)

            continue


        # Register candidate file information

        pending_files.append({

            "file_name": file_name,

            "stage_path": stage_path,

            "file_size_bytes": file_size,

            "stage_checksum": checksum

        })


    # 5. Apply deterministic batch size limit

    pending_files.sort(

        key=lambda item: item["stage_path"]

    )

    total_pending = len(pending_files)

    selected_files = pending_files[:int(max_files)]


    # 6. Return file detection summary

    return {

        "status": "SUCCESS",

        "total_stage_files": len(stage_files),

        "already_loaded_count": len(skipped_files),

        "pending_file_count": total_pending,

        "selected_file_count": len(selected_files),

        "max_files_per_batch": int(max_files),

        "skipped_files": skipped_files,

        "unsupported_files": unsupported_files,

        "selected_files": selected_files

    }

$$;


CALL NIFTY50_DB.UTIL.SP_DETECT_EOD_FILES(200);


SELECT
    'RAW_RECORDS' AS METRIC,
    COUNT(*) AS TOTAL
FROM NIFTY50_DB.RAW.EOD_LANDING

UNION ALL

SELECT
    'FACT_RECORDS',
    COUNT(*)
FROM NIFTY50_DB.CLEAN.FACT_STOCK_DAILY

UNION ALL

SELECT
    'PENDING_CDC_RECORDS',
    COUNT(*)
FROM NIFTY50_DB.RAW.EOD_LANDING_STREAM;