# NIFTY50 Snowflake Analytics

An end-to-end Snowflake data engineering and portfolio analytics platform supporting historical stock market analysis, incremental batch processing, change data capture, slowly changing dimensions and automated portfolio rebalancing simulation.

## Project Objective

Build a modular cloud data warehouse that transforms historical stock market records into business-ready analytical datasets and configurable portfolio strategy results.

## Key Features

- Historical stock market data ingestion.
- Incremental CSV batch ingestion.
- Snowflake Streams-based CDC.
- Hash-based change detection.
- SCD Type 1 and Type 2 company dimensions.
- Historical symbol normalization.
- Incremental stock fact MERGE.
- Affected-date sector fact processing.
- Sector and company performance analytics.
- Configurable portfolio strategy simulation.
- Threshold-based portfolio rebalancing.
- Transaction cost calculation.
- Buy-and-hold comparison.
- Python batch orchestration.
- Pipeline, batch and step-level auditing.
- Watermark management.
- Daily scheduling configuration.
- GitHub source version management.

## Architecture

```mermaid
flowchart LR
    A[CSV Sources] --> B[Internal Stage]
    B --> C[RAW]
    C --> D[CDC and Validation]
    D --> E[CLEAN]
    E --> F[ANALYTICS]
    E --> G[STRATEGY]
    F --> H[Power BI]
    G --> H
    I[Python Orchestration] -.-> C
    I -.-> E
    I -.-> F
    I -.-> G
```

## Technology Stack

| Component | Technology |
|---|---|
| Data Warehouse | Snowflake |
| Transformation | SQL |
| Automation | Python and Snowpark |
| Strategy Calculation | Pandas |
| CDC | Snowflake Streams |
| Scheduling | Snowflake Tasks |
| Source Storage | Snowflake Internal Stage |
| Version Control | GitHub |
| Business Intelligence | Power BI – Planned |

## Database Architecture

Database: NIFTY50_DB

| Schema | Responsibility |
|---|---|
| RAW | Source ingestion |
| CLEAN | Dimensions, facts and transformations |
| ANALYTICS | Business-ready analytical datasets |
| STRATEGY | Portfolio simulation and rebalancing |
| UTIL | Operational auditing and metadata |

## Dataset Summary

| Metric | Observed Value |
|---|---:|
| Historical stock fact records | 235192 |
| Company dimension records | 50 |
| Sector dimension records | 13 |
| Sector daily fact records | 51403 |
| Company performance records | 49 |
| Active sector strategies | 2 |
| Portfolio daily records | 10612 |
| Portfolio holding records | 31836 |
| Rebalance event records | 850 |

The counts represent a development validation snapshot dated December 20, 2026.

## Processing Strategy

| Component | Processing Method |
|---|---|
| Initial historical load | Full load |
| Incremental ingestion | File-based batch |
| Stock facts | CDC and MERGE |
| Company dimension | SCD Type 1 and Type 2 |
| Sector facts | Affected-date refresh |
| Analytics | Full refresh |
| Portfolio simulation | Full historical recomputation |

## Portfolio Strategies

### CORE4_EQUAL

Equal-weight allocation across four configured sectors.

### IT_HC_5050

Equal-weight allocation between IT and Healthcare.

The strategy engine calculates portfolio returns, allocation drift, scheduled reviews, transaction costs and threshold-based rebalancing.

## Incremental Processing Validation

A synthetic three-record incremental batch was executed successfully.

| Change Type | Records |
|---|---:|
| INSERT | 1 |
| UPDATE | 1 |
| UNCHANGED | 1 |
| DELETE | 0 |
| REJECTED | 0 |

Historical fact records were restored after validation.

Synthetic source records and audit evidence are retained for traceability.

## Execution Workflow

1. Initialize pipeline and batch.
2. Detect new source files.
3. Register and ingest files.
4. Consume EOD stream changes.
5. Validate and merge stock records.
6. Finalize ingestion statistics.
7. Capture affected trading dates.
8. Refresh sector facts.
9. Refresh analytical tables.
10. Execute portfolio simulation.
11. Publish strategy results.
12. Update the watermark.
13. Record final pipeline status.

## Automation

Main orchestration notebook:

python/NIFTY50_BATCH_ORCHESTRATOR.ipynb

Scheduled execution notebook:

python/NIFTY50_DAILY_SCHEDULER.ipynb

Schedule:

Daily at 7 PM IST.

Manual end-to-end notebook execution has been validated successfully.

Scheduled task configuration is complete. Actual background execution verification remains pending.

## Repository Structure

```text
NIFTY50-ANALYTICS/
├── config/
├── docs/
├── python/
├── sql/
│   ├── ddl/
│   ├── dml/
│   ├── procedures/
│   └── validation/
├── requirements.txt
└── README.md
```

## Documentation

- [System Architecture](docs/architecture.md)
- [Logical Data Model](docs/logical_data_model.md)
- [Physical Data Model](docs/physical_data_model.md)
- [Data Dictionary](docs/data_dictionary.md)
- [Batch, CDC and SCD Strategy](docs/batch_cdc_scd.md)
- [Portfolio Strategy and Rebalancing](docs/strategy_rebalancing.md)
- [Git Version Management](docs/git_strategy.md)
- [Operational Runbook](docs/runbook.md)

## Version Control

Development branch: Praveen

Repository:

https://github.com/praveen5451ananth/NIFTY50-SNOWFLAKE-ANALYTICS

SQL and Python implementation files are maintained using Snowflake Workspaces and GitHub.

## Project Status

- Snowflake environment: Implemented.
- Historical ingestion: Implemented.
- Incremental stock ingestion: Implemented and tested.
- CDC processing: Implemented.
- SCD Type 1 and Type 2: Implemented.
- Sector analytics: Implemented.
- Portfolio strategy: Implemented.
- Batch orchestration: Implemented and tested.
- Automatic scheduling: Configured.
- Logical and physical data models: Documented.
- Power BI dashboard: Pending.

## Future Enhancements

- Azure external stage integration.
- Automated market data collection.
- Automated company snapshot ingestion.
- Incremental portfolio checkpoint processing.
- Incremental analytical refresh.
- Automated retry and recovery.
- Production security roles.
- CI/CD deployment.
- Immutable release version tracking.

## Disclaimer

This project is a development proof of concept for data engineering and historical portfolio analytics.

Historical index membership is reconstructed from seed data. Portfolio results are simulations and may be affected by survivorship bias, historical data quality and simplified trading assumptions.

The platform does not provide live investment execution or guaranteed investment returns.
