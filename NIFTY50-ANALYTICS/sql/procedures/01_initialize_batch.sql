USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;

CREATE OR REPLACE PROCEDURE UTIL.SP_INITIALIZE_BATCH(
    PIPELINE_NAME VARCHAR,
    BATCH_TYPE VARCHAR,
    ENVIRONMENT VARCHAR,
    TRIGGERED_BY VARCHAR
)

RETURNS VARIANT

LANGUAGE PYTHON

RUNTIME_VERSION = '3.12'

PACKAGES = ('snowflake-snowpark-python')

HANDLER = 'main'

EXECUTE AS OWNER

AS
$$

from uuid import uuid4


def main(
    session,
    pipeline_name,
    batch_type,
    environment,
    triggered_by
):

    # 1. Generate unique identifiers

    run_id = str(uuid4())

    batch_id = (
        batch_type.upper()
        + "_"
        + uuid4().hex[:16].upper()
    )

    # 2. Begin transaction

    session.sql("BEGIN TRANSACTION").collect()

    try:

        # 3. Register pipeline execution

        session.sql("""

            INSERT INTO NIFTY50_DB.UTIL.PIPELINE_RUN (

                RUN_ID,
                PIPELINE_NAME,
                ENVIRONMENT,
                RUN_STATUS,
                TRIGGERED_BY,
                START_TIME

            )

            VALUES (

                ?, ?, ?,
                'RUNNING',
                ?,
                CURRENT_TIMESTAMP()

            )

        """, params=[

            run_id,
            pipeline_name,
            environment,
            triggered_by

        ]).collect()


        # 4. Register batch execution

        session.sql("""

            INSERT INTO NIFTY50_DB.UTIL.BATCH_AUDIT (

                BATCH_ID,
                RUN_ID,
                BATCH_TYPE,
                BATCH_STATUS,
                FILE_COUNT,
                ROWS_LOADED,
                ROWS_REJECTED,
                ROWS_INSERTED,
                ROWS_UPDATED,
                ROWS_DELETED,
                ROWS_UNCHANGED,
                START_TIME

            )

            VALUES (

                ?, ?, ?,
                'RUNNING',
                0, 0, 0, 0, 0, 0, 0,
                CURRENT_TIMESTAMP()

            )

        """, params=[

            batch_id,
            run_id,
            batch_type

        ]).collect()


        # 5. Commit audit records

        session.sql("COMMIT").collect()


        # 6. Return batch information

        return {

            "status": "SUCCESS",
            "run_id": run_id,
            "batch_id": batch_id,
            "pipeline_name": pipeline_name,
            "batch_type": batch_type,
            "environment": environment,
            "message": "Batch initialized successfully"

        }


    except Exception:

        session.sql("ROLLBACK").collect()

        raise

$$;

CALL NIFTY50_DB.UTIL.SP_INITIALIZE_BATCH(
    'NIFTY50_DAILY_PIPELINE',
    'EOD',
    'DEV',
    'MANUAL_TEST'
);

SELECT *
FROM NIFTY50_DB.UTIL.PIPELINE_RUN
ORDER BY START_TIME DESC
LIMIT 5;

SELECT *
FROM NIFTY50_DB.UTIL.BATCH_AUDIT
ORDER BY START_TIME DESC
LIMIT 5;