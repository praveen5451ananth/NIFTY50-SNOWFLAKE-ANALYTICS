# NIFTY50 Analytics – Git and Version Management Strategy

## 1. Objective

GitHub is used to maintain source code history, support collaboration, track implementation changes and enable controlled deployment of Snowflake SQL and Python workflows.

## 2. Repository Configuration

| Parameter | Value |
|---|---|
| Repository | NIFTY50-SNOWFLAKE-ANALYTICS |
| Development branch | Praveen |
| Integration branch | main |
| Platform | GitHub |
| Development environment | Snowflake Workspace |
| Snowflake Git repository | NIFTY50_DB.UTIL.NIFTY50_GIT_REPO |

Repository URL:

https://github.com/praveen5451ananth/NIFTY50-SNOWFLAKE-ANALYTICS

## 3. Repository Structure

```text
NIFTY50-ANALYTICS/
├── config/
├── docs/
│   ├── architecture.md
│   ├── logical_data_model.md
│   ├── physical_data_model.md
│   ├── data_dictionary.md
│   ├── batch_cdc_scd.md
│   ├── strategy_rebalancing.md
│   ├── git_strategy.md
│   └── runbook.md
├── python/
│   ├── NIFTY50_STRATEGY_ENGINE.ipynb
│   ├── INCREMENTAL_BATCH_TEST.ipynb
│   ├── NIFTY50_BATCH_ORCHESTRATOR.ipynb
│   ├── NIFTY50_DAILY_SCHEDULER.ipynb
│   └── NIFTY50_DATA_MODEL_EXPORT.ipynb
├── sql/
│   ├── ddl/
│   ├── dml/
│   ├── procedures/
│   └── validation/
├── requirements.txt
└── README.md
```

The structure represents the intended maintained project layout. Repository contents must be verified after committing and pushing.

## 4. Branching Strategy

### Current Development Branches

- main
- Praveen
- Deva

The Praveen branch contains the current development implementation.

### Proposed Production Branching Model

| Branch | Responsibility |
|---|---|
| main | Approved stable implementation |
| develop | Integrated development changes |
| feature/* | New functionality |
| bugfix/* | Development defect corrections |
| release/* | Release preparation |
| hotfix/* | Urgent production corrections |

The proposed production branching model is not yet enforced.

## 5. Development Workflow

1. Select the appropriate development branch.
2. Create or modify SQL, Python or documentation files.
3. Execute changes in the development Snowflake environment.
4. Validate the resulting data and processing behavior.
5. Review modified files.
6. Commit changes with a meaningful message.
7. Push changes to GitHub.
8. Refresh the Snowflake Git repository.
9. Validate repository-based execution.
10. Submit a pull request for integration when required.

## 6. Commit Message Convention

Use descriptive commit messages with a consistent prefix.

| Prefix | Purpose |
|---|---|
| feat | New functionality |
| fix | Defect correction |
| docs | Documentation |
| refactor | Code restructuring |
| test | Validation and testing |
| chore | Repository maintenance |
| perf | Performance improvement |

Examples:

```text
feat: implement incremental EOD batch ingestion
feat: add SCD type 1 and type 2 processing
feat: implement sector portfolio rebalancing
fix: align strategy staging table schemas
test: validate insert update and unchanged CDC records
docs: add logical and physical data models
docs: document batch orchestration and recovery
```

## 7. Semantic Versioning

The proposed release strategy follows semantic versioning.

Format:

MAJOR.MINOR.PATCH

| Version Component | Meaning |
|---|---|
| MAJOR | Breaking architecture or interface changes |
| MINOR | Backward-compatible functionality |
| PATCH | Backward-compatible fixes |

Example release progression:

| Version | Proposed Milestone |
|---|---|
| v0.1.0 | Snowflake setup and historical ingestion |
| v0.2.0 | Dimensions and fact processing |
| v0.3.0 | CDC and SCD implementation |
| v0.4.0 | Sector analytics |
| v0.5.0 | Strategy simulation |
| v0.6.0 | Batch orchestration and scheduling |
| v1.0.0 | Validated initial end-to-end release |

These versions represent a proposed release plan. They are not existing Git tags unless explicitly created.

## 8. SQL Version Management

DDL and DML scripts are maintained separately.

### DDL

Contains database objects, schemas, tables, views, streams and structural migrations.

### DML

Contains ingestion, reference data loading, MERGE operations, analytical refreshes and strategy publishing.

### Procedures

Contains Python stored procedures and automation logic.

### Validation

Contains data quality, reconciliation, incremental processing and metadata verification queries.

Applied structural migrations should not be silently rewritten in a production environment. New migration scripts should be introduced for subsequent schema changes.

## 9. Snowflake Git Integration

The Snowflake Git repository is refreshed using:

```sql
ALTER GIT REPOSITORY
    NIFTY50_DB.UTIL.NIFTY50_GIT_REPO
FETCH;
```

Available branches can be inspected using:

```sql
SHOW GIT BRANCHES IN
    NIFTY50_DB.UTIL.NIFTY50_GIT_REPO;
```

Repository files can be inspected using:

```sql
LIST @NIFTY50_DB.UTIL.NIFTY50_GIT_REPO/branches/Praveen/NIFTY50-ANALYTICS/;
```

The orchestrator executes SQL transformation files from the Praveen branch.

## 10. Deployment Version Strategy

The current implementation executes SQL from a mutable development branch.

For production reproducibility, deployments should reference an approved immutable Git commit or release tag.

Pipeline audit tables contain fields for code version and Git commit identifiers.

Automatic population of these fields is a future enhancement.

Scheduled notebook code bundles must be reviewed and redeployed when notebook implementation changes.

## 11. Rollback Strategy

Code rollback and data rollback are separate operations.

Code rollback involves restoring a previously approved implementation.

Data rollback may require:

- Transaction rollback.
- Snowflake Time Travel where available.
- Controlled backup restoration.
- Corrective DML.
- Reprocessing affected business dates.

Reverting Git code does not automatically restore Snowflake table contents.

## 12. Security Rules

Never commit:

- Passwords.
- Access tokens.
- Azure storage keys.
- Private keys.
- Connection secrets.
- Sensitive production datasets.

Connection management should use approved Snowflake integrations and secure secret management.

## 13. Future Enhancements

- Pull request approval rules.
- Protected production branches.
- Automated CI/CD.
- SQL linting and automated tests.
- Immutable deployment versions.
- Automated release tags.
- Git commit tracking in pipeline audits.
- Environment-specific deployment configuration.

## 14. Conclusion

GitHub provides source history and development traceability for the NIFTY50 platform.

The current development workflow uses Snowflake Workspaces and Git-connected SQL execution. Production release governance and automated deployment controls are proposed enhancements.