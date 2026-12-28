# Acceptance tests

Run from the repository root. Python standard library supports the unit tests. Optional offline packages are pinned in tests/requirements.txt.

    python -m unittest discover -s tests
    python tests/profile.py "path/to/archive (1).zip"
    python tests/offline.py "path/to/archive (1).zip"

The profile reads the 50 per-stock files and the two consolidated files. The offline harness uses DuckDB and SQLGlot to adapt Snowflake syntax, replace COPY with local CSV reads and emulate result publication. It exercises generated procedure logic. It skips the lateral holdings view. It cannot validate Snowflake access checks, actual COPY, Python package support, procedure scope, tasks, concurrent execution or Streamlit. See local_results.txt.

## Live acceptance

Run QUICK_START.md. Expect 235192 price observations from 2000-01-03 to 2021-04-30, 50 current companies and 65 original symbols. Missing counts: Trades 114848, Deliverable Volume 16077 and %Deliverble 16077. Verify no anomalies in 12_reconcile. Running B001 a second time should return SKIPPED and preserve the facts. Confirm audit status and the three AI projections. Run permission tests individually. A failed permission check is expected only for the deliberate denial tests.

## Isolated scenarios

Use a separate empty training account with the same object names. The procedure uses fixed NIFTY50_DB. Never mix test batches into B001. Upload tests/sample_data/DEMO1 through DEMO3 as named folders and run sql/validation/10_demo.sql. Expect one Type 1 correction and one price update for DEMO2. Its replay skips. DEMO3 changes industry and its invalid volume is quarantined. Expect two dimension versions and a single unchanged last accepted price of 102. A folder with no inputs should fail and leave no new business rows. Examine AUDIT.ERROR_LOG before moving on. Regenerate sample files with python tests/make_demo.py.
