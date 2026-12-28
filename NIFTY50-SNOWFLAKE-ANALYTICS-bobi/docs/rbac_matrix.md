# Access boundaries

| Role | Direct scope |
|---|---|
| SYSADMIN | Setup and ownership of deployed objects including the fixed owner-rights procedure |
| NIFTY50_DEVELOPER | Existing Silver/Gold CREATE TABLE and VIEW, usage on project containers, append/read PIPELINE_RUN, read step events and call runner |
| NIFTY50_PIPELINE_ROLE | Use warehouse, database, UTIL and call the procedure. No direct writes. |
| NIFTY50_ANALYST | Selected Gold views and portfolio output |
| NIFTY50_AUDITOR | Audit events, row snapshots and audit views |
| NIFTY50_AI_READER | Three secure AI views only, plus required container usage |

The fresh bundle does not assign roles to users. Switch to SECURITYADMIN and grant only what the training login needs, for example:

    GRANT ROLE NIFTY50_DEVELOPER TO USER "YOUR_LOGIN";

Never enter passwords in SQL files. Inspect inherited grants and PUBLIC separately. The upgrade preserves existing grants. Restrict developer execution to trusted operators: the procedure can process any valid staged batch folder. Approved administrators stage the files. The existing developer INSERT on PIPELINE_RUN allows manual test events. Replay detection therefore relies on the separately protected N50_EVENTS table. Admins can change stored audit data. This is not a tamper-proof external archive.

For a stricter deployment, move procedure ownership to a dedicated least-privilege service role after granting explicit table and stage permissions and retesting. Do not grant SYSADMIN to a service user. No custom role receives write access to the staged source files. Test actual audience login permissions before sharing a dashboard.
