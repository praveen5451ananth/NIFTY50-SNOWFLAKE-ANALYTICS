# Operations

Use one writer per environment. Each incoming folder must contain the full current master plus a nonempty price delta. Use uppercase delivery IDs matching [A-Z][A-Z0-9_]{0,39}. Never reuse an ID for changed bytes. Retain original staged deliveries. Do not process historical snapshots out of order. The high-water date is informational so that late price corrections remain possible.

For the next delivery use B002/ and the same case-sensitive filenames. Replace B001 in both LIST and CALL. Run outside an explicit transaction with autocommit enabled. A STARTED event commits independently. The next transaction updates a singleton control row, checks for an earlier successful batch, then processes files and publishes results. A completed ID returns SKIPPED. A new ID with identical price observations produces no Gold price changes. Analytical views are live and the portfolio is fully recomputed, so large backfills may require additional capacity. Review total run time, query profile and credit use.

On handled failure all batch writes including raw rows roll back, followed by separate committed FAILED events. Inspect the CALL error, AUDIT.ERROR_LOG and file names. Retry unchanged files after resolving a transient cause. Put corrected files in a new folder. A hard interruption can leave STARTED without a terminal event. Check active queries and the protected success marker before retrying. An administrative error during logging may require query history. For successful runs with price rejects send a correction delta. Never delete a success marker to force replay.

For unattended operation deploy sql/tasks/optional_queue.sql only after manual validation and grant review. SYSADMIN must have the required task privilege. A new task is suspended. The example checks one queued delivery on weekday evenings in India. Make sure both files are staged before an administrator queues the ID. Check task history if work stalls. Fix or mark invalid queue items as CANCELLED before resuming a failed task. An existing task is not replaced or suspended by this script. Do not run the VM scheduler and the task simultaneously. Optional VM command: python python/run_batch.py B002 --connection nifty50. Requires requirements.txt and an approved named connection outside the project with NIFTY50_PIPELINE_ROLE assigned.

## Troubleshooting

- Unknown stage or missing file: check role, exact names, folder prefix, inferred .gz suffix and LIST results.
- Package error: check permitted Snowpark Python runtime 3.11, package terms and account policy. No local Python installation is needed for Snowsight.
- No strategy output: check industry labels, availability of all configured sectors and at least two prices per company.
- Privilege errors: check CURRENT_ROLE(), SHOW GRANTS and the owning role. Avoid broad administrator grants as a shortcut.
- Mismatched prior setup: compare DESC TABLE and procedure signatures to the bundle. Deploy in an isolated training account if an earlier standalone version conflicts.
