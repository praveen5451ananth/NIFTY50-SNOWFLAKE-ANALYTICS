# NIFTY50 Analytics – Batch Processing, CDC and SCD Strategy

## 1. Objective

The batch processing framework automates data ingestion, incremental change detection, data transformation, historical dimension management and analytical publishing within Snowflake.

The primary objectives are:

- Reduce unnecessary historical data processing.
- Process newly available source files.
- Maintain historical data consistency.
- Prevent duplicate file ingestion.
- Track batch-level and pipeline-level execution.
- Support failure identification and recovery.
- Automate daily pipeline execution.

## 2. Batch Processing Architecture

```mermaid
flowchart TD
    A[Source CSV Files] --> B[Snowflake Internal Stage]
    B --> C[File Detection]
    C --> D[Batch Initialization]
    D --> E[File Manifest Registration]
    E --> F[COPY INTO RAW]
    F --> G[Snowflake Streams]
    G --> H[Staging and Validation]
    H --> I[CDC Change Classification]
    I --> J[MERGE Stock Facts]
    J --> K[Capture Affected Dates]
    K --> L[Refresh Sector Facts]
    L --> M[Refresh Analytics]
    M --> N[Python Strategy Engine]
    N --> O[Publish Strategy Results]
    O --> P[Update Watermark]
    P --> Q[Power BI Reporting]
```

## 3. Batch Configuration

| Parameter | Configuration |
|---|---|
| Processing mode | Batch and incremental |
| Maximum files per batch | 200 |
| Batch type | EOD |
| Source format | CSV |
| Landing storage | Snowflake Internal Stage |
| Processing warehouse | NIFTY50_WH |
| Execution language | SQL and Python |
| Scheduling frequency | Daily |
| Scheduled time | 7 PM IST |
| Environment | DEV |
| Overlapping scheduled execution | Disabled |

## 4. Batch Lifecycle

Each execution generates a unique RUN_ID and BATCH_ID.

The RUN_ID identifies the complete pipeline execution.

The BATCH_ID identifies a specific ingestion batch.

### Batch Status

| Status | Description |
|---|---|
| RUNNING | Batch initialized |
| RAW_LOADED | Source records loaded into RAW |
| SUCCESS | Batch processed successfully |
| SUCCESS_WITH_REJECTS | Batch completed with rejected records |
| NO_DATA | No new source files available |
| FAILED | Processing failed |
| CANCELLED | Abandoned or test batch closed |

### Pipeline Status

| Status | Description |
|---|---|
| RUNNING | Pipeline execution started |
| EOD_COMPLETED | EOD processing completed |
| CORE_COMPLETED | Core analytical processing completed |
| STRATEGY_COMPLETED | Strategy publishing completed |
| SUCCESS | End-to-end processing completed |
| NO_DATA | No new ingestion files |
| FAILED | Pipeline execution failed |
| CANCELLED | Pipeline execution cancelled |

A NO_DATA ingestion batch does not prevent downstream analytical and strategy refreshes.

## 5. Batch Management Tables

| Table | Responsibility |
|---|---|
| UTIL.PIPELINE_RUN | Overall pipeline execution history |
| UTIL.BATCH_AUDIT | Batch status and processing statistics |
| UTIL.STEP_AUDIT | Individual processing step execution |
| UTIL.FILE_MANIFEST | File registration and ingestion status |
| UTIL.CDC_CHANGE_LOG | Insert, update and delete history |
| UTIL.DQ_RESULTS | Repository for data quality check results |
| UTIL.DQ_REJECTED_ROWS | Invalid source records |
| UTIL.LOAD_WATERMARK | Latest successfully processed business date |

## 6. Python Stored Procedures

| Procedure | Responsibility |
|---|---|
| SP_INITIALIZE_BATCH | Generate run and batch identifiers |
| SP_DETECT_EOD_FILES | Detect unprocessed source files |
| SP_LOAD_EOD_BATCH | Register and ingest source files |
| SP_FINALIZE_EOD_BATCH | Calculate batch processing statistics |

All procedures are implemented inside the UTIL schema using Python and Snowpark.

## 7. File Detection Strategy

The pipeline lists files available in the internal stage.

File names are compared against successfully loaded entries in FILE_MANIFEST.

Previously loaded files are skipped.

New CSV files are selected according to the maximum batch size.

Unsupported file types are excluded.

The current implementation assumes unique and immutable source file names.

Content-based duplicate detection is a future enhancement.

## 8. Incremental Loading Strategy

The initial historical load processes the complete source dataset.

Subsequent batches process newly registered files.

Incremental processing avoids repeatedly loading the complete historical dataset into RAW and merging every historical fact.

The incoming incremental CSV format must follow the established column order and normalized measurement units.

### Processing Layers

| Layer | Processing Strategy |
|---|---|
| RAW ingestion | New files only |
| Stock staging | Stream changes only |
| Stock facts | Incremental MERGE |
| Company dimension | Incremental SCD processing |
| Sector facts | Affected trading dates only |
| Analytics | Full refresh |
| Portfolio strategy | Full historical recomputation |

## 9. Change Data Capture

Snowflake Streams identify changes in source and clean tables.

The pipeline uses the following streams:

- RAW.EOD_LANDING_STREAM
- RAW.COMPANY_LANDING_STREAM
- CLEAN.FACT_STOCK_DAILY_STREAM
- CLEAN.DIM_COMPANY_STREAM

CDC processing captures changes without repeatedly scanning all source records for ingestion.

### CDC Classification

| Change Type | Processing Action |
|---|---|
| INSERT | Insert a new business record |
| UPDATE | Update an existing changed record |
| DELETE | Soft-delete an existing record when requested |
| UNCHANGED | Skip unnecessary fact updates |
| NOOP_DELETE | Ignore deletion of a nonexistent record |

The implemented incremental CSV loader currently generates UPSERT actions. Source-driven DELETE ingestion is not yet automated.

## 10. Hash-Based Change Detection

Stock records use a SHA-256 row hash to compare incoming business attributes against existing fact records.

Business key:

TRADE_DATE + SYMBOL

Processing rules:

- Business key does not exist: INSERT.
- Business key exists and row hash differs: UPDATE.
- Business key exists and row hash matches: UNCHANGED.
- Valid delete action: apply soft-delete logic.

Change events are recorded in UTIL.CDC_CHANGE_LOG.

## 11. Staging and Data Quality

Incoming records are standardized before fact processing.

Validation includes:

- Valid trading date.
- Valid stock symbol.
- Registered batch identifier.
- Supported record action.
- Valid closing price.
- High price greater than or equal to low price.
- Closing price within the high-low range.
- Nonnegative volume and turnover.
- Duplicate business key handling.
- Daily return quality classification.

Invalid records are stored in UTIL.DQ_REJECTED_ROWS.

Suspect daily returns are flagged and excluded from applicable analytical calculations.

The DQ_RESULTS table is available for structured quality metrics but is not currently populated.

## 12. Slowly Changing Dimensions

The company dimension supports both SCD Type 1 and SCD Type 2.

Physical table:

CLEAN.DIM_COMPANY

### SCD Type 1

Type 1 updates descriptive attributes without creating a new historical version.

Applicable attributes:

- COMPANY_NAME
- ISIN
- NSE_INDUSTRY

Existing descriptive attributes are corrected directly.

### SCD Type 2

Type 2 preserves historical versions when tracked business attributes change.

Applicable attributes:

- SECTOR_CODE
- IS_INDEX_MEMBER

Historical tracking columns:

| Column | Purpose |
|---|---|
| COMPANY_SK | Surrogate key |
| SYMBOL | Business identifier |
| EFFECTIVE_FROM | Version start date |
| EFFECTIVE_TO | Version end date |
| IS_CURRENT | Current version indicator |
| VERSION_NUMBER | Historical version number |
| SCD2_HASH | Tracked attribute hash |
| FIRST_BATCH_ID | Initial batch identifier |
| LAST_BATCH_ID | Latest processing batch |

### Type 2 Processing

1. Identify a changed tracked attribute.
2. Close the existing current version.
3. Set its effective end date.
4. Mark the previous version as inactive.
5. Insert a new current version.
6. Increment the version number.
7. Record the change in the CDC audit log.

Out-of-order company snapshots are quarantined.

Full index-list removal detection and automated daily company snapshot ingestion remain future enhancements.

## 13. Symbol Normalization

Historical company symbols are mapped to standardized symbols using:

CLEAN.SYMBOL_ALIAS

The normalized stock view is:

CLEAN.VW_STOCK_NORMALIZED

Examples:

| Historical Symbol | Standardized Symbol |
|---|---|
| INFOSYSTCH | INFY |
| HEROHONDA | HEROMOTOCO |
| UTIBANK | AXISBANK |
| TISCO | TATASTEEL |
| TELCO | TATAMOTORS |
| MUNDRAPORT | ADANIPORTS |

Normalization is implemented through a view for the historical dataset.

Physical historical fact reconciliation and automatic refresh after alias changes are future enhancements.

## 14. Affected-Date Processing

Stock and company changes can affect historical sector calculations.

The pipeline captures affected trading dates into:

CLEAN.STG_AFFECTED_DATES

Sector facts are recalculated only for affected dates.

This reduces unnecessary sector-level historical processing.

Analytics and portfolio strategy calculations currently use full refresh processing to preserve cumulative calculation consistency.

## 15. Watermark Strategy

The watermark table stores the latest successfully processed business date.

Table:

UTIL.LOAD_WATERMARK

| Column | Description |
|---|---|
| PIPELINE_NAME | Processing pipeline |
| WATERMARK_DATE | Latest processed business date |
| LAST_SUCCESSFUL_BATCH_ID | Successful batch identifier |
| LAST_RUN_ID | Pipeline execution identifier |
| UPDATED_AT | Watermark update timestamp |

The watermark advances only after successful downstream processing and a successful ingestion batch without rejected records.

NO_DATA batches do not advance the watermark.

Synthetic incremental test records are excluded from watermark advancement.

The watermark is a processing progress indicator. File manifest detection remains the primary mechanism for identifying new source files.

Historical baseline watermark:

2021-04-30

## 16. Batch Orchestration

The Python orchestration notebook controls the execution sequence.

Main notebook:

python/NIFTY50_BATCH_ORCHESTRATOR.ipynb

Scheduled notebook:

python/NIFTY50_DAILY_SCHEDULER.ipynb

### Execution Sequence

1. Validate unfinished batches.
2. Initialize the pipeline and batch.
3. Detect and load new files.
4. Process EOD stream records when new data exists.
5. Merge stock facts.
6. Finalize ingestion statistics.
7. Capture affected trading dates.
8. Refresh affected sector facts.
9. Refresh analytical tables.
10. Execute the portfolio strategy engine.
11. Publish strategy results.
12. Advance the watermark when eligible.
13. Update the final pipeline status.

Each executed processing step is recorded in STEP_AUDIT.

SQL transformation scripts are executed from the GitHub-connected Snowflake Git repository.

## 17. Automatic Scheduling

| Configuration | Value |
|---|---|
| Database | NIFTY50_DB |
| Schema | UTIL |
| Task | NIFTY50_DAILY_SCHEDULER_task_9EC95463 |
| Schedule | USING CRON 0 19 * * * Asia/Calcutta |
| Execution frequency | Daily |
| Runtime | Python 3.12 |
| Compute pool | SYSTEM_COMPUTE_POOL_CPU |
| Task query warehouse | COMPUTE_WH |
| Notebook processing warehouse | NIFTY50_WH |
| Task state | Started |
| Overlap policy | NO_OVERLAP |

Manual end-to-end notebook execution has been validated.

Actual background task execution verification remains pending.

The task processes files available in the internal stage. Automatic external market data collection is not currently implemented.

## 18. Failure Handling and Recovery

The pipeline uses transaction controls for critical database operations.

When a processing failure occurs:

1. Roll back the active transaction where applicable.
2. Record the error message.
3. Mark the relevant batch or pipeline as failed.
4. Stop dependent processing.
5. Inspect audit records and pending stream changes.
6. Resolve the underlying issue before restarting.

The pipeline includes checks for unfinished batches.

Automatic retries, distributed locking and complete automated recovery from partially completed runs remain future enhancements.

## 19. Incremental Processing Test Results

A synthetic three-record batch was used to validate incremental processing.

| Metric | Result |
|---|---:|
| Incoming records | 3 |
| Inserted records | 1 |
| Updated records | 1 |
| Unchanged records | 1 |
| Deleted records | 0 |
| Rejected records | 0 |
| Batch status | SUCCESS |

The historical fact table was restored after testing.

| Table | Records |
|---|---:|
| RAW.EOD_LANDING | 235195 |
| CLEAN.FACT_STOCK_DAILY | 235192 |
| CLEAN.DIM_COMPANY | 50 |
| CLEAN.FACT_SECTOR_DAILY | 51403 |

Synthetic RAW records and CDC audit records are retained as testing evidence and must be excluded from future historical replay.

## 20. Current Limitations and Future Enhancements

- Azure external storage integration.
- Automated NSE market data collection.
- Content-based file duplicate detection.
- Automated company snapshot ingestion.
- Full index membership removal detection.
- Automated retry and recovery framework.
- Incremental analytical refresh.
- Incremental portfolio state management.
- Structured data quality metric publishing.
- Production role-based access control.
- Immutable Git commit-based deployment.

## 21. Conclusion

The implemented framework supports batch ingestion, incremental fact processing, CDC auditing, SCD historical tracking, affected-date processing, Python orchestration and scheduled execution configuration.

The architecture separates source ingestion, transformation, analytical publishing and strategy computation to improve maintainability, traceability and scalability.