# NIFTY50 Analytics – Operational Runbook

## 1. Purpose

This runbook describes pipeline execution, monitoring, validation and recovery procedures for the NIFTY50 Analytics development environment.

## 2. Environment Setup

```sql
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;
USE SCHEMA UTIL;
```

ACCOUNTADMIN is used in the development environment. Production execution should use dedicated operational roles.

## 3. Pre-Execution Checks

Check the internal source stage.

```sql
LIST @NIFTY50_DB.RAW.NIFTY_INT_STAGE;
```

Detect pending files.

```sql
CALL NIFTY50_DB.UTIL.SP_DETECT_EOD_FILES(200);
```

Check unfinished ingestion batches.

```sql
SELECT *
FROM NIFTY50_DB.UTIL.BATCH_AUDIT
WHERE BATCH_STATUS IN ('RUNNING', 'RAW_LOADED')
ORDER BY START_TIME DESC;
```

Do not start another manual pipeline while an existing execution is active.

## 4. Manual Pipeline Execution

Open the following notebook:

python/NIFTY50_DAILY_SCHEDULER.ipynb

Select the configured CPU runtime and compute pool.

Execute Run All.

Expected final pipeline status:

SUCCESS

An ingestion status of NO_DATA is valid when no new source files are available.

## 5. Scheduled Execution

Task name:

NIFTY50_DAILY_SCHEDULER_task_9EC95463

Schedule:

Daily at 7 PM IST.

Check task configuration.

```sql
SHOW TASKS IN SCHEMA NIFTY50_DB.UTIL;
```

Trigger a manual background execution.

```sql
EXECUTE TASK NIFTY50_DB.UTIL."NIFTY50_DAILY_SCHEDULER_task_9EC95463";
```

Task execution is asynchronous.

Check task history.

```sql
SELECT
    NAME,
    STATE,
    SCHEDULED_TIME,
    QUERY_START_TIME,
    COMPLETED_TIME,
    ERROR_CODE,
    ERROR_MESSAGE
FROM TABLE(
    NIFTY50_DB.INFORMATION_SCHEMA.TASK_HISTORY(
        RESULT_LIMIT => 100
    )
)
WHERE NAME ILIKE 'NIFTY50_DAILY_SCHEDULER%'
ORDER BY SCHEDULED_TIME DESC;
```

Expected successful state:

SUCCEEDED

## 6. Pipeline Monitoring

### Pipeline Run History

```sql
SELECT *
FROM NIFTY50_DB.UTIL.PIPELINE_RUN
ORDER BY START_TIME DESC
LIMIT 20;
```

### Batch History

```sql
SELECT *
FROM NIFTY50_DB.UTIL.BATCH_AUDIT
ORDER BY START_TIME DESC
LIMIT 20;
```

### Step Execution History

```sql
SELECT *
FROM NIFTY50_DB.UTIL.STEP_AUDIT
ORDER BY START_TIME DESC
LIMIT 50;
```

### File Manifest

```sql
SELECT
    FILE_NAME,
    BATCH_ID,
    FILE_STATUS,
    ROWS_LOADED,
    REGISTERED_AT,
    LOADED_AT
FROM NIFTY50_DB.UTIL.FILE_MANIFEST
ORDER BY REGISTERED_AT DESC;
```

## 7. CDC Monitoring

```sql
SELECT
    TABLE_NAME,
    CHANGE_TYPE,
    COUNT(*) AS CHANGE_COUNT
FROM NIFTY50_DB.UTIL.CDC_CHANGE_LOG
GROUP BY TABLE_NAME, CHANGE_TYPE
ORDER BY TABLE_NAME, CHANGE_TYPE;
```

Check pending EOD stream records.

```sql
SELECT COUNT(*) AS PENDING_EOD_RECORDS
FROM NIFTY50_DB.RAW.EOD_LANDING_STREAM;
```

Check pending fact stream records.

```sql
SELECT COUNT(*) AS PENDING_FACT_CHANGES
FROM NIFTY50_DB.CLEAN.FACT_STOCK_DAILY_STREAM;
```

Check pending affected dates.

```sql
SELECT COUNT(*) AS PENDING_AFFECTED_DATES
FROM NIFTY50_DB.CLEAN.STG_AFFECTED_DATES
WHERE PROCESSED_AT IS NULL;
```

Pending changes should normally be zero after successful processing when no concurrent source changes exist.

## 8. Data Quality Monitoring

```sql
SELECT
    SOURCE_TABLE,
    REJECT_REASON,
    COUNT(*) AS REJECTED_RECORDS
FROM NIFTY50_DB.UTIL.DQ_REJECTED_ROWS
GROUP BY SOURCE_TABLE, REJECT_REASON
ORDER BY REJECTED_RECORDS DESC;
```

Historical rejected records are retained for audit purposes.

Check duplicate stock business keys.

```sql
SELECT
    TRADE_DATE,
    SYMBOL,
    COUNT(*) AS RECORD_COUNT
FROM NIFTY50_DB.CLEAN.FACT_STOCK_DAILY
GROUP BY TRADE_DATE, SYMBOL
HAVING COUNT(*) > 1;
```

Expected result: zero rows.

Check duplicate current company versions.

```sql
SELECT
    SYMBOL,
    COUNT(*) AS CURRENT_VERSIONS
FROM NIFTY50_DB.CLEAN.DIM_COMPANY
WHERE IS_CURRENT = TRUE
GROUP BY SYMBOL
HAVING COUNT(*) > 1;
```

Expected result: zero rows.

## 9. Strategy Validation

```sql
SELECT *
FROM NIFTY50_DB.STRATEGY.STRATEGY_SCORECARD;
```

Check portfolio allocation weights.

```sql
SELECT
    STRATEGY_ID,
    TRADE_DATE,
    SUM(ACTUAL_WEIGHT) AS TOTAL_WEIGHT
FROM NIFTY50_DB.STRATEGY.FACT_PORTFOLIO_HOLDING_DAILY
GROUP BY STRATEGY_ID, TRADE_DATE
HAVING ABS(SUM(ACTUAL_WEIGHT) - 1) > 0.000001;
```

Expected result: zero rows.

## 10. Watermark Monitoring

```sql
SELECT *
FROM NIFTY50_DB.UTIL.LOAD_WATERMARK;
```

The watermark should advance only after eligible successful processing.

NO_DATA batches must not advance the watermark.

The historical baseline is April 30, 2021.

## 11. Historical Baseline

| Table | Observed Records |
|---|---:|
| RAW.EOD_LANDING | 235195 |
| CLEAN.FACT_STOCK_DAILY | 235192 |
| CLEAN.DIM_COMPANY | 50 |
| CLEAN.DIM_DATE | 13149 |
| CLEAN.FACT_SECTOR_DAILY | 51403 |
| ANALYTICS.SECTOR_DAILY_PERFORMANCE | 51403 |
| ANALYTICS.SECTOR_ANNUAL_PERFORMANCE | 214 |
| ANALYTICS.SECTOR_ERA_PERFORMANCE | 59 |
| ANALYTICS.SECTOR_SCORECARD | 10 |
| ANALYTICS.COMPANY_PERFORMANCE | 49 |
| STRATEGY.FACT_PORTFOLIO_DAILY | 10612 |
| STRATEGY.FACT_PORTFOLIO_HOLDING_DAILY | 31836 |
| STRATEGY.FACT_REBALANCE_EVENT | 850 |
| STRATEGY.STRATEGY_SCORECARD | 2 |

These counts are historical validation baselines, not permanent expected counts.

## 12. Failure Recovery

### Scenario 1: No New Files

Expected ingestion status: NO_DATA.

No corrective action is required.

Downstream processing may still execute.

### Scenario 2: Unfinished Batch

Inspect BATCH_AUDIT, PIPELINE_RUN, FILE_MANIFEST, staging tables and pending stream records.

Confirm whether the original execution is still active.

Only cancel an abandoned empty batch after verifying that no data was loaded and no execution remains active.

Do not blindly cancel partially processed batches.

### Scenario 3: File Ingestion Failure

Inspect the source file, file format and error message.

Correct invalid source formatting.

Review file manifest status and Snowflake load history before retrying.

Do not use FORCE=TRUE without assessing duplicate ingestion risk.

### Scenario 4: Transformation Failure

Identify the failed SQL script using STEP_AUDIT.

Inspect staging records and pending stream changes.

Correct the underlying transformation issue.

Resume processing from an appropriate recovery point.

### Scenario 5: Strategy Failure

Inspect active configurations and target allocations.

Verify required sector return data.

Check portfolio weights and staging results.

Recompute and publish strategy results after resolving the issue.

### Scenario 6: Scheduled Task Failure

Inspect task history and notebook execution logs.

Verify runtime, compute pool, warehouse, repository access and notebook dependencies.

Review whether the deployed code bundle contains the expected notebook version.

## 13. Git Repository Refresh

```sql
ALTER GIT REPOSITORY
    NIFTY50_DB.UTIL.NIFTY50_GIT_REPO
FETCH;
```

```sql
LIST @NIFTY50_DB.UTIL.NIFTY50_GIT_REPO/branches/Praveen/NIFTY50-ANALYTICS/;
```

Verify required SQL files before running the orchestrator.

## 14. Cost Management

Suspend scheduled execution when the development environment is not required.

```sql
ALTER TASK
    NIFTY50_DB.UTIL."NIFTY50_DAILY_SCHEDULER_task_9EC95463"
SUSPEND;
```

Resume when required.

```sql
ALTER TASK
    NIFTY50_DB.UTIL."NIFTY50_DAILY_SCHEDULER_task_9EC95463"
RESUME;
```

Monitor warehouse and compute pool usage.

Stop unused notebook services where appropriate.

Avoid repeated unnecessary full historical strategy executions.

## 15. Operational Limitations

The current implementation is a development proof of concept.

Automated external data collection, comprehensive retries, distributed locking, automated recovery and incremental portfolio checkpoints are not implemented.

Historical synthetic test records must be excluded from future full source replay.

Manual notebook execution has been validated. Background scheduled execution must be verified separately.