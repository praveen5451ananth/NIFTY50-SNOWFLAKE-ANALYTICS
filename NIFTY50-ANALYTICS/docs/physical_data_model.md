# NIFTY50 Analytics – Physical Data Model

## 1. Environment

| Component | Configuration |
|---|---|
| Platform | Snowflake |
| Database | NIFTY50_DB |
| Processing Warehouse | NIFTY50_WH |
| Storage | Snowflake Internal Stage |
| Processing Language | SQL and Python |
| Python Runtime | Python 3.12 |
| Version Control | GitHub – Praveen branch |
| Orchestration | Snowflake Notebook |
| Scheduling | Snowflake Task |
| Reporting | Power BI – Planned |

## 2. Physical Architecture

The database contains five schemas.

| Schema | Responsibility |
|---|---|
| RAW | Source data ingestion |
| CLEAN | Standardization, dimensions, facts and CDC processing |
| ANALYTICS | Business-ready analytical tables |
| STRATEGY | Portfolio simulation and rebalancing |
| UTIL | Auditing, metadata, data quality and pipeline management |

## 3. RAW Schema

| Table | Purpose | Records |
|---|---|---:|
| EOD_LANDING | Historical and incremental stock records | 235195 |
| COMPANY_LANDING | Company snapshot records | 50 |

RAW preserves source records, including synthetic incremental test evidence.

## 4. CLEAN Schema

| Table | Purpose | Records |
|---|---|---:|
| DIM_COMPANY | SCD Type 1 and Type 2 company dimension | 50 |
| DIM_DATE | Calendar dimension | 13149 |
| DIM_MARKET_ERA | Market period classification | 8 |
| DIM_SECTOR | Sector dimension | 13 |
| FACT_STOCK_DAILY | Daily stock observations | 235192 |
| FACT_SECTOR_DAILY | Aggregated sector observations | 51403 |
| INDUSTRY_SECTOR_MAP | Industry classification mapping | 30 |
| SYMBOL_ALIAS | Historical symbol mapping | 17 |
| STG_AFFECTED_DATES | Incremental refresh dates | 0 |
| STG_COMPANY | Company staging records | 50 |
| STG_COMPANY_CHANGESET | Company change classification | 50 |
| STG_EOD | Stock staging records | 3 |
| STG_EOD_CHANGESET | Stock change classification | 3 |

### Views

- VW_STOCK_NORMALIZED
- V_CORPORATE_ACTIONS_DETECTED
- V_DIM_COMPANY_CURRENT
- V_STOCK_DAILY_ENRICHED

## 5. ANALYTICS Schema

| Table | Grain | Records |
|---|---|---:|
| COMPANY_PERFORMANCE | Company | 49 |
| SECTOR_DAILY_PERFORMANCE | Date and sector | 51403 |
| SECTOR_ANNUAL_PERFORMANCE | Year and sector | 214 |
| SECTOR_ERA_PERFORMANCE | Market era and sector | 59 |
| SECTOR_SCORECARD | Sector | 10 |

### Views

- V_IT_VS_HEALTHCARE_ANNUAL
- V_IT_VS_HEALTHCARE_ERA
- V_IT_VS_HEALTHCARE_SCORECARD

## 6. STRATEGY Schema

| Table | Purpose | Records |
|---|---|---:|
| DIM_SECTOR_STRATEGY | Active sector strategy configuration | 2 |
| SECTOR_TARGET_ALLOCATION | Sector target weights | 6 |
| FACT_PORTFOLIO_DAILY | Daily portfolio performance | 10612 |
| FACT_PORTFOLIO_HOLDING_DAILY | Daily sector holdings | 31836 |
| FACT_REBALANCE_EVENT | Strategy review and trade events | 850 |
| STG_PORTFOLIO_DAILY | Portfolio staging | 10612 |
| STG_PORTFOLIO_HOLDING_DAILY | Holdings staging | 31836 |
| STG_REBALANCE_EVENT | Rebalance staging | 850 |
| STRATEGY_SCORECARD | Strategy performance metrics | 2 |
| DIM_STRATEGY | Original stock strategy configuration | 0 |
| STRATEGY_TARGET_ALLOCATION | Original stock allocation configuration | 0 |

### Views

- V_CURRENT_REBALANCE_SIGNAL

The active implementation uses sector-based strategies.

The original stock-based configuration tables are retained but are not populated.

## 7. UTIL Schema

| Table | Purpose | Records |
|---|---|---:|
| BATCH_AUDIT | Batch execution statistics | 28 |
| PIPELINE_RUN | Pipeline execution history | 28 |
| STEP_AUDIT | Individual processing step history | 56 |
| CDC_CHANGE_LOG | Historical change events | 235244 |
| DQ_REJECTED_ROWS | Rejected source records | 50 |
| DQ_RESULTS | Data quality result repository | 0 |
| FILE_MANIFEST | File registration and ingestion status | 3 |
| LOAD_WATERMARK | Latest processed business date | 1 |
| BACKUP_INCREMENTAL_TEST_FACT | Incremental testing backup | 5306 |

### Views

- V_PIPELINE_HEALTH

## 8. Physical Business Keys

| Table | Intended Key or Grain |
|---|---|
| DIM_DATE | DATE_KEY |
| DIM_COMPANY | COMPANY_SK |
| DIM_SECTOR | SECTOR_CODE |
| DIM_MARKET_ERA | ERA_ID |
| FACT_STOCK_DAILY | TRADE_DATE, SYMBOL |
| FACT_SECTOR_DAILY | TRADE_DATE, SECTOR_CODE |
| DIM_SECTOR_STRATEGY | STRATEGY_ID |
| SECTOR_TARGET_ALLOCATION | STRATEGY_ID, SECTOR_CODE, EFFECTIVE_FROM |
| FACT_PORTFOLIO_DAILY | STRATEGY_ID, TRADE_DATE |
| FACT_PORTFOLIO_HOLDING_DAILY | STRATEGY_ID, TRADE_DATE, SECTOR_CODE |
| FACT_REBALANCE_EVENT | STRATEGY_ID, REVIEW_DATE, SECTOR_CODE |

These are intended model keys. Declared physical constraints must be verified against Snowflake metadata.

## 9. Incremental Processing Design

Snowflake Streams capture changes in landing and clean tables.

Staging tables standardize and validate records.

Change sets classify incoming records before MERGE operations.

Affected trading dates determine incremental sector fact refreshes.

Analytics and strategy results currently use full refresh processing.

## 10. Scheduling

The daily scheduler is configured for 7 PM IST using a Snowflake task and Python code bundle.

Overlapping task execution is disabled.

Manual notebook execution has been validated successfully. Background scheduled execution verification remains pending.

## 11. Physical Design Considerations

Snowflake manages micro-partition storage automatically.

Standard table primary and foreign key constraints are generally informational.

Data integrity is maintained through validation, deduplication, MERGE operations and transaction controls.

## 12. Inventory Notes

Record counts represent the observed database snapshot on December 20, 2026.

Audit, staging and CDC counts may change with subsequent executions.

Synthetic test records are retained in RAW and audit history, while historical fact records have been restored.

Company performance contains 49 companies against 50 company dimension records. This discrepancy requires further investigation.

Column-level definitions and declared constraints are maintained separately in the data dictionary.