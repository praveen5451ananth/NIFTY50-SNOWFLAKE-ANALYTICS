# Deployment map

The two deployment scripts are standalone builds. Run exactly one. Do not execute every SQL file in alphabetical order.

| Order | Source modules | Purpose |
|---|---|---|
| Fresh only | sql/setup/01 through 05 | Warehouse, database, schemas, base roles and grants. The bundle excludes 03's personal user assignment and role switch. |
| Both | sql/setup/06_pipeline_roles.sql | Runner and read-only AI interface |
| Both | sql/audit/01_create_pipeline_run.sql | Existing table retained, grants checked by reissuing |
| Both | sql/setup/07_storage.sql | Stage, file format, storage, strategy and control tables |
| Both | sql/silver/05_quality_views.sql | Alias mapping and row checks |
| Both | sql/gold/05_views.sql | Metrics and portfolio reporting |
| Both | sql/audit/07_audit_views.sql | Reconciliation, lineage and access |
| Both | sql/procedures/08_pipeline.sql | Snowpark run handler |
| Both | ai_ready/consumption_views.sql | Limited Gold projections |
| Manual | sql/bronze/08_load_batch.sql | Stage inspection and execution |
| Manual | sql/validation/09_verify.sql, 11_rbac.sql, 12_reconcile.sql | Acceptance |
| Optional | sql/tasks/optional_queue.sql | Suspended task for admin-queued batches |

The two historical RBAC tests 01/02 are learning artifacts. Do not rerun the destructive cleanup in 02 against a shared table. The isolated test 10 is for a separate training account only.

DDL is not a single rollback unit. Existing tables remain under IF NOT EXISTS. Views and procedure are replaced. Save prior definitions and grants before upgrading an existing workflow. Existing objects with different columns are not migrated by IF NOT EXISTS.

Rebuild from the project root with python python/build.py. This embeds python/portfolio.py and python/pipeline.py and regenerates the Silver checks, procedure and both deployment files. Runtime strategy settings come from GOLD.DIM_STRATEGY. The config JSON and seeds are reference copies. When altering initial strategy membership update the storage seed SQL and corresponding JSON. Existing populated settings are preserved.
