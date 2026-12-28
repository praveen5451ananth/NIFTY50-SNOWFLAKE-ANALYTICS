# NIFTY50 | Snowflake capstone

Start with **QUICK_START.md**. For Bobi's existing account use the upgrade route. No Snowflake credentials or GitHub connection are needed to inspect this package. Run the SQL in Snowsight using your authorized account.

| Area | Entry point |
|---|---|
| Deployment | EXECUTION_ORDER.md |
| Data model, grain and lineage | docs/architecture.md |
| Column mappings, quality and audit | docs/data_dictionary.md |
| Security | docs/rbac_matrix.md |
| Batch operations and recovery | docs/runbook.md |
| Local and Snowflake tests | docs/testing_guide.md |
| Evaluation | docs/viva_questions.md |
| Apps | dashboard/README.md |

Bobi's branch snapshot 406a3ece079976a6d34994eea249c309ed65623d supplies the five original setup scripts and two verification scripts. Original README is archived under docs. The earlier audit SQL was absent from the branch and reconstructed from the table and grant exports. Praveen's reference snapshot 45cc4beb588d07e3f9a613752267b55e9fad999b informed the batch pattern, historical aliases, company history, portfolio review and benchmark concepts. No dependency on Praveen's branch or credentials.

Local verification covers real input data and synthetic events. Production approval still requires live Snowflake compilation, role tests, concurrency and cost observations, and authorization for any company data. The AI component is a read-only data interface for a later application. No LLM is deployed.
