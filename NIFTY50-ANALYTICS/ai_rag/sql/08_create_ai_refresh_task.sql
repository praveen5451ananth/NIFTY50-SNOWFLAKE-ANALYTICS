-- =============================================================================
-- 08_create_ai_refresh_task.sql
-- Purpose : Schedule the AI refresh after the existing daily pipeline.
--   Existing task NIFTY50_DAILY_SCHEDULER runs at 19:00 Asia/Calcutta. It is
--   NOT modified (adding a child task would require suspending it). Instead
--   this task runs at 19:45 IST and only starts a warehouse when the AI-owned
--   stream shows that a pipeline batch was recorded since the last refresh.
--   SYSTEM$STREAM_HAS_DATA is evaluated without a warehouse, so days with no
--   batch cost nothing.
-- Run as  : ACCOUNTADMIN (owner of the AI procedures).
-- =============================================================================
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE SCHEMA NIFTY50_DB.AI;

CREATE TASK IF NOT EXISTS AI_KNOWLEDGE_REFRESH_TASK
  WAREHOUSE = NIFTY50_WH
  SCHEDULE = 'USING CRON 45 19 * * * Asia/Calcutta'
  USER_TASK_TIMEOUT_MS = 1800000          -- 30 minute guardrail
  SUSPEND_TASK_AFTER_NUM_FAILURES = 3
  COMMENT = 'Incremental NIFTY50 AI knowledge refresh after the daily pipeline'
  WHEN SYSTEM$STREAM_HAS_DATA('NIFTY50_DB.AI.AI_BATCH_AUDIT_STREAM')
AS
  CALL NIFTY50_DB.AI.SP_REFRESH_AI_LAYER('TASK');

ALTER TASK AI_KNOWLEDGE_REFRESH_TASK RESUME;

-- Validation
SHOW TASKS LIKE 'AI_KNOWLEDGE_REFRESH_TASK' IN SCHEMA NIFTY50_DB.AI;

-- Run immediately (for testing) and inspect history
-- EXECUTE TASK NIFTY50_DB.AI.AI_KNOWLEDGE_REFRESH_TASK;
SELECT name, state, scheduled_time, completed_time, error_message
FROM TABLE(NIFTY50_DB.INFORMATION_SCHEMA.TASK_HISTORY(TASK_NAME => 'AI_KNOWLEDGE_REFRESH_TASK'))
ORDER BY scheduled_time DESC LIMIT 10;

-- To pause the AI refresh without touching the business pipeline:
-- ALTER TASK NIFTY50_DB.AI.AI_KNOWLEDGE_REFRESH_TASK SUSPEND;
