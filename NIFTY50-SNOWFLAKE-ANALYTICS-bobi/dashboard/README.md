# Two Streamlit in Snowflake apps

After SQL validation, use Snowsight to create two separate Streamlit apps with an approved app owner and NIFTY50_WH. Use a dedicated application schema and an owner with the necessary app creation rights. For the market app the owner needs NIFTY50_ANALYST data access. For the operations app the owner needs NIFTY50_AUDITOR data access. Do not use SYSADMIN as an app owner. App creation, package availability and sharing require separate account-specific grants.

Paste streamlit_app.py into the first app and operations.py into the second. Use a warehouse runtime with streamlit, pandas and snowflake-snowpark-python. Review the first pages before sharing. Keep operations restricted to the auditing audience, because owner-rights execution can disclose results to app viewers. Apps have fixed read queries and bound user input. They do not schedule batches.

Smoke test: verify 235192 observations, 50 firms, historical dates, two strategies and matching run totals. Compare one stock close with a direct Gold query. Inspect audit results separately. A demo with one sector will have no portfolio results.
