-- =============================================================================
-- 10_deploy_streamlit.sql
-- Purpose : Deploy the NIFTY50 AI Streamlit in Snowflake app (warehouse runtime).
--
-- Packaging: Streamlit in Snowflake (warehouse runtime) needs the entrypoint
-- at the ROOT of the source location, and only files under that location are
-- importable. The deploy therefore copies the app, its dependency file and
-- every python/ module + config/ai_config.yaml FLAT into one stage folder:
--
--   @NIFTY50_DB.AI.STREAMLIT_STAGE/nifty50_ai/
--       streamlit_app.py  environment.yml  .streamlit/config.toml
--       ai_config.yaml    snowflake_session.py  guardrails.py  knowledge_retriever.py
--       analyst_service.py  query_router.py  llm_service.py  ai_logger.py
--
-- Upload (from the repository root, Snowflake CLI):
--   snow stage copy ai_rag/streamlit/streamlit_app.py  @NIFTY50_DB.AI.STREAMLIT_STAGE/nifty50_ai/ --overwrite
--   snow stage copy ai_rag/streamlit/environment.yml   @NIFTY50_DB.AI.STREAMLIT_STAGE/nifty50_ai/ --overwrite
--   snow stage copy ai_rag/streamlit/.streamlit/config.toml @NIFTY50_DB.AI.STREAMLIT_STAGE/nifty50_ai/.streamlit/ --overwrite
--   snow stage copy "ai_rag/python/*.py"               @NIFTY50_DB.AI.STREAMLIT_STAGE/nifty50_ai/ --overwrite
--   snow stage copy ai_rag/config/ai_config.yaml       @NIFTY50_DB.AI.STREAMLIT_STAGE/nifty50_ai/ --overwrite
-- (or Snowsight: Data > Databases > NIFTY50_DB > AI > Stages > STREAMLIT_STAGE > + Files)
--
-- Security: the app runs with OWNER'S RIGHTS. It is created by (and owned by)
-- the least-privilege role NIFTY50_AI_APP (read-only business data, insert-only logs).
-- Viewers receive USAGE on the Streamlit object only.
-- =============================================================================
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE SCHEMA NIFTY50_DB.AI;

CREATE STAGE IF NOT EXISTS STREAMLIT_STAGE
  DIRECTORY = (ENABLE = TRUE)
  ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE')
  COMMENT = 'Source files for the NIFTY50 AI Streamlit app';
GRANT READ ON STAGE STREAMLIT_STAGE TO ROLE NIFTY50_AI_APP;

-- ... upload the files listed above, then:
LIST @STREAMLIT_STAGE/nifty50_ai/;

-- Viewer access to the containing database/schema (granted by ACCOUNTADMIN)
GRANT USAGE ON DATABASE NIFTY50_DB TO ROLE DATA_ANALYST;
GRANT USAGE ON SCHEMA NIFTY50_DB.AI TO ROLE DATA_ANALYST;
GRANT USAGE ON DATABASE NIFTY50_DB TO ROLE BI_DEVELOPER;
GRANT USAGE ON SCHEMA NIFTY50_DB.AI TO ROLE BI_DEVELOPER;

-- Ownership of a Streamlit cannot be transferred, so the least-privilege
-- role creates it and therefore owns it (owner's rights execution).
USE ROLE NIFTY50_AI_APP;
USE SECONDARY ROLES NONE;
USE WAREHOUSE NIFTY50_WH;

CREATE STREAMLIT IF NOT EXISTS NIFTY50_DB.AI.NIFTY50_AI_APP
  FROM '@NIFTY50_DB.AI.STREAMLIT_STAGE/nifty50_ai'
  MAIN_FILE = 'streamlit_app.py'
  QUERY_WAREHOUSE = NIFTY50_WH
  TITLE = 'NIFTY50 AI — Stock Market Intelligence Assistant'
  COMMENT = 'RAG assistant over NIFTY50_DB (Cortex Search + Cortex Analyst + AI_COMPLETE)';

-- Viewers (granted by the owner role)
GRANT USAGE ON STREAMLIT NIFTY50_DB.AI.NIFTY50_AI_APP TO ROLE DATA_ANALYST;
GRANT USAGE ON STREAMLIT NIFTY50_DB.AI.NIFTY50_AI_APP TO ROLE BI_DEVELOPER;
GRANT USAGE ON STREAMLIT NIFTY50_DB.AI.NIFTY50_AI_APP TO ROLE NIFTY50_AI_ADMIN;

-- After uploading new file versions, the next app session picks them up.
-- To force a refresh of the live version:
-- ALTER STREAMLIT NIFTY50_DB.AI.NIFTY50_AI_APP COMMIT;  -- only for apps with a live version

USE ROLE ACCOUNTADMIN;
SHOW STREAMLITS IN SCHEMA NIFTY50_DB.AI;
