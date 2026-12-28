# NIFTY50 Analytics – System Architecture

## 1. Project Overview

NIFTY50 Analytics is a Snowflake-based data engineering and analytical platform designed to process historical stock market data, manage incremental changes, analyze sector performance and simulate portfolio rebalancing strategies.

The platform combines SQL, Python, Snowpark, Snowflake Streams, stored procedures, GitHub version control and scheduled orchestration.

Power BI is the planned business intelligence reporting layer.

## 2. Architecture Diagram

```mermaid
flowchart TD
    A[Kaggle Historical CSV] --> D[Snowflake Internal Stage]
    B[Incremental EOD CSV] --> D
    C[Reference Seed Files] --> D

    D --> E[RAW Schema]
    E --> F[Snowflake Streams]
    F --> G[Staging and Validation]
    G --> H[CLEAN Schema]

    H --> I[Stock and Sector Facts]
    H --> J[SCD Company Dimensions]

    I --> K[ANALYTICS Schema]
    I --> L[Python Strategy Engine]
    L --> M[STRATEGY Schema]

    K --> N[Power BI]
    M --> N

    O[UTIL Schema] -.-> E
    O -.-> H
    O -.-> K
    O -.-> M

    P[GitHub Repository] --> Q[Python Orchestrator]
    R[Snowflake Scheduled Task] --> Q
    Q --> E
    Q --> H
    Q --> K
    Q --> M
```

## 3. Technology Stack

| Technology | Responsibility |
|---|---|
| Snowflake | Cloud data warehouse |
| SQL | Data definition and transformation |
| Python | Automation and strategy simulation |
| Snowpark | Python interaction with Snowflake |
| Pandas | Portfolio calculations |
| Snowflake Streams | Change data capture |
| Snowflake Tasks | Scheduled execution |
| Internal Stage | Source file storage |
| GitHub | Source code version control |
| Power BI | Planned visualization and reporting |

## 4. Layered Architecture

### RAW Layer

Stores source records with minimal transformation.

Responsibilities:

- Historical data ingestion.
- Incremental file ingestion.
- Source metadata preservation.
- CDC stream generation.

### CLEAN Layer

Transforms source records into standardized business entities.

Responsibilities:

- Data validation.
- Symbol normalization.
- SCD Type 1 and Type 2 processing.
- Incremental fact merging.
- Sector aggregation.
- Affected-date processing.

### ANALYTICS Layer

Provides business-ready analytical datasets.

Responsibilities:

- Daily sector performance.
- Annual sector performance.
- Market era analysis.
- Sector scorecards.
- Company performance.

### STRATEGY Layer

Supports portfolio simulation and rebalancing.

Responsibilities:

- Strategy configuration.
- Effective-dated target allocation.
- Daily portfolio valuation.
- Allocation drift calculation.
- Rebalancing decisions.
- Transaction cost calculation.
- Buy-and-hold comparison.

### UTIL Layer

Provides operational management across the warehouse.

Responsibilities:

- Pipeline auditing.
- Batch auditing.
- Step-level logging.
- File manifest management.
- CDC change history.
- Rejected record storage.
- Watermark management.

## 5. Processing Architecture

The platform uses a hybrid processing strategy.

| Processing Component | Method |
|---|---|
| Initial historical ingestion | Full load |
| New source files | Incremental batch |
| Stock fact processing | CDC and MERGE |
| Company dimension | SCD Type 1 and Type 2 |
| Sector fact processing | Affected-date refresh |
| Analytical tables | Full refresh |
| Portfolio strategy | Full historical recomputation |

## 6. Orchestration Architecture

The Python orchestration notebook controls processing dependencies and execution order.

Snowflake stored procedures manage batch initialization, file detection, ingestion and finalization.

SQL scripts are executed from the GitHub-connected Snowflake repository.

The scheduled notebook is configured to run daily at 7 PM IST.

Manual end-to-end execution has been validated successfully.

## 7. Architecture Decisions

| Decision | Rationale |
|---|---|
| ELT instead of external ETL | Use Snowflake compute for transformations |
| Layered schemas | Separate source, clean and analytical responsibilities |
| Streams instead of full source scans | Identify incremental changes |
| MERGE instead of complete fact replacement | Preserve existing records and process changes |
| SCD Type 2 instead of overwriting all attributes | Preserve historical company versions |
| Python for portfolio simulation | Support sequential and state-dependent calculations |
| SQL for warehouse transformations | Enable scalable set-based processing |
| GitHub instead of isolated scripts | Maintain source history and collaboration |
| Internal stage | Enable development without external Azure access |

## 8. Security and Governance

The development environment currently uses ACCOUNTADMIN.

Production deployment should use dedicated least-privilege roles for ingestion, transformation, orchestration and reporting.

Credentials must not be committed to GitHub.

The Power BI connection should use a restricted reporting role.

## 9. Current Limitations

- Azure external storage integration is deferred.
- Automated external market data collection is not implemented.
- Historical index membership is reconstructed from seed data.
- Analytics and strategy calculations use full refresh processing.
- Automated company snapshot processing is not integrated into the daily orchestrator.
- Production retry, recovery and locking mechanisms require enhancement.
- Scheduled task execution verification remains pending.
- Power BI dashboard implementation is pending.

## 10. Conclusion

The architecture provides a modular foundation for historical market analytics, incremental data engineering and portfolio strategy simulation.

The separation of ingestion, transformation, analytical processing and orchestration supports future scalability and production hardening.