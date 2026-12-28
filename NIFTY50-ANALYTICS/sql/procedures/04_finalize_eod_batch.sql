DESC TABLE NIFTY50_DB.CLEAN.STG_EOD_CHANGESET;

SELECT *
FROM NIFTY50_DB.CLEAN.STG_EOD_CHANGESET
WHERE BATCH_ID = 'EOD_C0A9B1D9A7F34BD7';

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;

CREATE OR REPLACE PROCEDURE UTIL.SP_FINALIZE_EOD_BATCH(
    RUN_ID VARCHAR,
    BATCH_ID VARCHAR
)
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.12'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'main'
EXECUTE AS OWNER
AS
$$

def main(session, run_id, batch_id):

    batch = session.sql("""
        SELECT ROWS_LOADED
        FROM NIFTY50_DB.UTIL.BATCH_AUDIT
        WHERE RUN_ID = ?
        AND BATCH_ID = ?
        AND BATCH_STATUS = 'RAW_LOADED'
    """, params=[run_id, batch_id]).collect()

    if len(batch) != 1:
        raise ValueError("Invalid batch or batch already finalized")

    loaded = int(batch[0][0])

    # Identify changeset action column

    columns = session.table(
        "NIFTY50_DB.CLEAN.STG_EOD_CHANGESET"
    ).columns

    action_column = next(
        (
            c for c in [
                "CHANGE_TYPE",
                "CHANGE_ACTION",
                "MERGE_ACTION",
                "CDC_ACTION",
                "SCD_ACTION",
                "ACTION_TYPE",
                "ACTION"
            ]
            if c in columns
        ),
        None
    )

    if action_column is None:
        raise ValueError(
            "Action column not found: " + str(columns)
        )

    # Calculate CDC statistics

    rows = session.sql(f"""
        SELECT {action_column}, COUNT(*)
        FROM NIFTY50_DB.CLEAN.STG_EOD_CHANGESET
        WHERE BATCH_ID = ?
        GROUP BY {action_column}
    """, params=[batch_id]).collect()

    counts = {
        str(row[0]): int(row[1])
        for row in rows
    }

    inserted = counts.get("INSERT", 0)
    updated = counts.get("UPDATE", 0)
    deleted = counts.get("DELETE", 0)

    unchanged = (
        counts.get("UNCHANGED", 0)
        + counts.get("NOOP_DELETE", 0)
    )

    rejected = int(session.sql("""
        SELECT COUNT(*)
        FROM NIFTY50_DB.CLEAN.STG_EOD
        WHERE BATCH_ID = ?
        AND REJECT_REASON IS NOT NULL
    """, params=[batch_id]).collect()[0][0])

    pending = int(session.sql("""
        SELECT COUNT(*)
        FROM NIFTY50_DB.CLEAN.STG_EOD
        WHERE BATCH_ID = ?
        AND MERGED_AT IS NULL
    """, params=[batch_id]).collect()[0][0])

    processed = inserted + updated + deleted + unchanged

    if pending > 0:
        raise ValueError("Batch contains unmerged records")

    if processed + rejected != loaded:
        raise ValueError(
            "Batch row reconciliation failed"
        )

    status = (
        "SUCCESS" if rejected == 0
        else "SUCCESS_WITH_REJECTS"
    )

    session.sql("BEGIN TRANSACTION").collect()

    try:

        session.sql("""
            UPDATE NIFTY50_DB.UTIL.BATCH_AUDIT
            SET
                BATCH_STATUS = ?,
                ROWS_PROCESSED = ?,
                ROWS_INSERTED = ?,
                ROWS_UPDATED = ?,
                ROWS_DELETED = ?,
                ROWS_UNCHANGED = ?,
                ROWS_REJECTED = ?,
                END_TIME = CURRENT_TIMESTAMP()
            WHERE RUN_ID = ?
            AND BATCH_ID = ?
        """, params=[
            status,
            processed,
            inserted,
            updated,
            deleted,
            unchanged,
            rejected,
            run_id,
            batch_id
        ]).collect()

        session.sql("""
            UPDATE NIFTY50_DB.UTIL.PIPELINE_RUN
            SET
                RUN_STATUS = 'EOD_COMPLETED'
            WHERE RUN_ID = ?
        """, params=[run_id]).collect()

        session.sql("COMMIT").collect()

    except Exception:

        session.sql("ROLLBACK").collect()
        raise

    return {
        "status": status,
        "run_id": run_id,
        "batch_id": batch_id,
        "rows_loaded": loaded,
        "rows_processed": processed,
        "rows_inserted": inserted,
        "rows_updated": updated,
        "rows_deleted": deleted,
        "rows_unchanged": unchanged,
        "rows_rejected": rejected
    }

$$;


CALL NIFTY50_DB.UTIL.SP_FINALIZE_EOD_BATCH(
    'ffc94CALL NIFTY50_DB.UTIL.SP_FINALIZE_EOD_BATCH(
    'ffc949ba-54a0-4be2-8a31-30ecc8054569',
    'EOD_C0A9B1D9A7F34BD7'
);9ba-54a0-4be2-8a31-30ecc8054569',
    'EOD_C0A9B1D9A7F34BD7'
);


SHOW PROCEDURES LIKE 'SP_FINALIZE_EOD_BATCH'
IN SCHEMA NIFTY50_DB.UTIL;

USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;

CALL NIFTY50_DB.UTIL.SP_FINALIZE_EOD_BATCH(
    'ffc949ba-54a0-4be2-8a31-30ecc8054569',
    'EOD_C0A9B1D9A7F34BD7'
);