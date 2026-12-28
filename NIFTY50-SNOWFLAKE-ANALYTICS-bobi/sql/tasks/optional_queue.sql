-- Optional admin deployment, separate from both bundles. No task runs automatically.
-- SYSADMIN needs the account EXECUTE TASK privilege before resuming.
USE ROLE SYSADMIN;
USE DATABASE NIFTY50_DB;
CREATE TASK IF NOT EXISTS UTIL.PROCESS_NEXT_BATCH
 WAREHOUSE=NIFTY50_WH SCHEDULE='USING CRON 0 19 * * MON-FRI Asia/Kolkata'
 SUSPEND_TASK_AFTER_NUM_FAILURES=1
AS
DECLARE
  next_batch VARCHAR;
BEGIN
  SELECT MIN_BY(batch_id,requested_at) INTO :next_batch FROM NIFTY50_DB.UTIL.BATCH_QUEUE WHERE state='READY';
  IF (next_batch IS NOT NULL) THEN
    CALL NIFTY50_DB.UTIL.RUN_N50(:next_batch);
    UPDATE NIFTY50_DB.UTIL.BATCH_QUEUE SET state='DONE' WHERE batch_id=:next_batch;
  END IF;
END;
-- Enable only after testing and checking credits. Replacing an existing task is not required.
-- INSERT INTO UTIL.BATCH_QUEUE(batch_id) VALUES('B002');
-- ALTER TASK UTIL.PROCESS_NEXT_BATCH RESUME;
-- ALTER TASK UTIL.PROCESS_NEXT_BATCH SUSPEND;
