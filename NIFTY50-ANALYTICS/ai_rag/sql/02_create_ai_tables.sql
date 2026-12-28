-- =============================================================================
-- 02_create_ai_tables.sql
-- Purpose : Create AI-layer tables. Idempotent: CREATE ... IF NOT EXISTS only,
--           so re-running never drops knowledge, logs or feedback.
-- Run as  : ACCOUNTADMIN or NIFTY50_AI_ADMIN, warehouse NIFTY50_WH.
-- =============================================================================
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE SCHEMA NIFTY50_DB.AI;

-- -----------------------------------------------------------------------------
-- AI_KNOWLEDGE_BASE
-- Grain   : one row per knowledge document (a company, a sector, a strategy,
--           an era, a pipeline summary, a curated concept, or an uploaded file).
-- Purpose : Natural-language "documents" generated from verified Snowflake data
--           plus curated documentation. CONTENT_HASH lets the refresh detect
--           changed documents so only those are re-chunked.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS AI_KNOWLEDGE_BASE (
    DOCUMENT_ID     STRING        NOT NULL COMMENT 'Stable key, e.g. COMPANY_PROFILE:INFY',
    DOCUMENT_TYPE   STRING        NOT NULL COMMENT 'Knowledge category (see AI_DOCUMENT_TYPES)',
    TITLE           STRING        NOT NULL COMMENT 'Human-readable title used in citations',
    CONTENT         STRING        NOT NULL COMMENT 'Natural-language document text',
    SOURCE_SCHEMA   STRING                 COMMENT 'Schema the facts were taken from',
    SOURCE_TABLE    STRING                 COMMENT 'Table/view (or stage file) the facts were taken from',
    SOURCE_KEY      STRING                 COMMENT 'Business key within the source',
    SECTOR_CODE     STRING                 COMMENT 'Filter attribute (NULL when not sector specific)',
    COMPANY_SYMBOL  STRING                 COMMENT 'Filter attribute (NULL when not company specific)',
    STRATEGY_ID     STRING                 COMMENT 'Filter attribute (NULL when not strategy specific)',
    AS_OF_DATE      DATE                   COMMENT 'Latest business date the facts describe',
    CONTENT_HASH    STRING        NOT NULL COMMENT 'SHA2 of TITLE||CONTENT; drives incremental chunking',
    IS_ACTIVE       BOOLEAN       NOT NULL DEFAULT TRUE COMMENT 'FALSE when the source record disappeared',
    CREATED_AT      TIMESTAMP_NTZ NOT NULL DEFAULT CURRENT_TIMESTAMP(),
    UPDATED_AT      TIMESTAMP_NTZ NOT NULL DEFAULT CURRENT_TIMESTAMP(),
    CONSTRAINT PK_AI_KNOWLEDGE_BASE PRIMARY KEY (DOCUMENT_ID)
) COMMENT = 'RAG knowledge documents generated from NIFTY50 project data and documentation';

-- -----------------------------------------------------------------------------
-- AI_DOCUMENT_CHUNKS
-- Grain   : one row per chunk of an active knowledge document.
-- Purpose : Source table of the Cortex Search service. SEARCH_TEXT is the
--           indexed column (title prefix + chunk), metadata columns become
--           filterable ATTRIBUTES and citation fields.
-- Change tracking is required by Cortex Search for incremental refresh.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS AI_DOCUMENT_CHUNKS (
    CHUNK_ID        STRING        NOT NULL COMMENT 'DOCUMENT_ID#<chunk_index>',
    DOCUMENT_ID     STRING        NOT NULL,
    CHUNK_INDEX     NUMBER(6,0)   NOT NULL COMMENT '0-based position in the document',
    CHUNK_COUNT     NUMBER(6,0)   NOT NULL COMMENT 'Number of chunks in the document',
    CHUNK_TEXT      STRING        NOT NULL COMMENT 'Raw chunk text shown in citations',
    SEARCH_TEXT     STRING        NOT NULL COMMENT 'Indexed text: [type] title + chunk text',
    DOCUMENT_TYPE   STRING        NOT NULL,
    TITLE           STRING        NOT NULL,
    SOURCE_SCHEMA   STRING,
    SOURCE_TABLE    STRING,
    SOURCE_KEY      STRING,
    SECTOR_CODE     STRING,
    COMPANY_SYMBOL  STRING,
    STRATEGY_ID     STRING,
    AS_OF_DATE      DATE,
    CONTENT_HASH    STRING        NOT NULL COMMENT 'Hash of the parent document version',
    UPDATED_AT      TIMESTAMP_NTZ NOT NULL DEFAULT CURRENT_TIMESTAMP(),
    CONSTRAINT PK_AI_DOCUMENT_CHUNKS PRIMARY KEY (CHUNK_ID)
) CHANGE_TRACKING = TRUE
  COMMENT = 'Chunked knowledge used as the Cortex Search corpus';

-- -----------------------------------------------------------------------------
-- AI_CURATED_DOCUMENTS
-- Grain   : one row per hand-written technical document (architecture, CDC, glossary...).
-- Purpose : Version-controlled concept documentation seeded by 03_build_knowledge_base.sql.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS AI_CURATED_DOCUMENTS (
    DOCUMENT_ID     STRING NOT NULL,
    DOCUMENT_TYPE   STRING NOT NULL,
    TITLE           STRING NOT NULL,
    CONTENT         STRING NOT NULL,
    UPDATED_AT      TIMESTAMP_NTZ NOT NULL DEFAULT CURRENT_TIMESTAMP(),
    CONSTRAINT PK_AI_CURATED_DOCUMENTS PRIMARY KEY (DOCUMENT_ID)
) COMMENT = 'Curated project concept documentation for the knowledge base';

-- -----------------------------------------------------------------------------
-- AI_STAGED_DOCUMENTS
-- Grain   : one row per file uploaded to @AI_DOCS_STAGE.
-- Purpose : Parsed text of uploaded Markdown/PDF docs; FILE_MD5 avoids re-parsing.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS AI_STAGED_DOCUMENTS (
    RELATIVE_PATH   STRING NOT NULL,
    FILE_MD5        STRING NOT NULL,
    FILE_SIZE_BYTES NUMBER,
    CONTENT         STRING,
    PARSE_STATUS    STRING NOT NULL COMMENT 'PARSED / FAILED / UNSUPPORTED',
    PARSE_MESSAGE   STRING,
    PARSED_AT       TIMESTAMP_NTZ NOT NULL DEFAULT CURRENT_TIMESTAMP(),
    CONSTRAINT PK_AI_STAGED_DOCUMENTS PRIMARY KEY (RELATIVE_PATH)
) COMMENT = 'Parsed text of documentation files uploaded to AI_DOCS_STAGE';

-- -----------------------------------------------------------------------------
-- AI_QUERY_LOG
-- Grain   : one row per assistant answer.
-- Purpose : Troubleshooting + cost/latency monitoring. Stores the question
--           (truncated to 500 chars), route, sources and timing; never stores
--           full answers, result sets or credentials.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS AI_QUERY_LOG (
    LOG_ID          STRING        NOT NULL COMMENT 'UUID generated by the app',
    SESSION_ID      STRING        NOT NULL COMMENT 'Random per-browser-session id',
    USER_NAME       STRING                 COMMENT 'Viewer user name from Streamlit',
    PAGE            STRING,
    QUESTION_TEXT   STRING                 COMMENT 'User question truncated to 500 chars',
    INTENT          STRING                 COMMENT 'DOCUMENT / ANALYTICAL / HYBRID / OUT_OF_SCOPE / BLOCKED',
    ROUTE           STRING                 COMMENT 'Tools used, e.g. SEARCH+ANALYST',
    MODEL           STRING,
    SEARCH_RESULTS  NUMBER,
    SOURCE_IDS      ARRAY                  COMMENT 'Cited CHUNK_IDs',
    SQL_SOURCE      STRING                 COMMENT 'CORTEX_ANALYST / TEMPLATE:<name> / NONE',
    SQL_ROWS        NUMBER,
    LATENCY_MS      NUMBER,
    STATUS          STRING                 COMMENT 'OK / NO_DATA / ERROR / BLOCKED',
    ERROR_CLASS     STRING                 COMMENT 'Exception class only, never the message',
    CREATED_AT      TIMESTAMP_NTZ NOT NULL DEFAULT CURRENT_TIMESTAMP(),
    CONSTRAINT PK_AI_QUERY_LOG PRIMARY KEY (LOG_ID)
) COMMENT = 'Non-sensitive metadata about assistant answers';

-- -----------------------------------------------------------------------------
-- AI_RESPONSE_FEEDBACK
-- Grain   : one row per thumbs up/down click.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS AI_RESPONSE_FEEDBACK (
    FEEDBACK_ID     STRING        NOT NULL,
    LOG_ID          STRING        NOT NULL COMMENT 'FK to AI_QUERY_LOG',
    SESSION_ID      STRING        NOT NULL,
    USER_NAME       STRING,
    RATING          NUMBER(1,0)   NOT NULL COMMENT '1 = helpful, -1 = not helpful',
    FEEDBACK_TEXT   STRING                 COMMENT 'Optional comment, truncated to 500 chars',
    CREATED_AT      TIMESTAMP_NTZ NOT NULL DEFAULT CURRENT_TIMESTAMP(),
    CONSTRAINT PK_AI_RESPONSE_FEEDBACK PRIMARY KEY (FEEDBACK_ID)
) COMMENT = 'User feedback on assistant answers';

-- -----------------------------------------------------------------------------
-- AI_REFRESH_AUDIT
-- Grain   : one row per AI knowledge refresh run.
-- -----------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS AI_REFRESH_AUDIT (
    REFRESH_ID        STRING        NOT NULL,
    TRIGGERED_BY      STRING,
    STARTED_AT        TIMESTAMP_NTZ NOT NULL,
    ENDED_AT          TIMESTAMP_NTZ,
    STATUS            STRING        NOT NULL COMMENT 'RUNNING / SUCCESS / FAILED',
    DOCS_INSERTED     NUMBER,
    DOCS_UPDATED      NUMBER,
    DOCS_DEACTIVATED  NUMBER,
    CHUNKS_DELETED    NUMBER,
    CHUNKS_INSERTED   NUMBER,
    MESSAGE           STRING,
    CONSTRAINT PK_AI_REFRESH_AUDIT PRIMARY KEY (REFRESH_ID)
) COMMENT = 'Audit trail of AI knowledge base refreshes';

-- Note: AI_CHAT_HISTORY is intentionally NOT created. Conversation history is
-- kept only in Streamlit session state (cleared when the browser session ends),
-- which satisfies the requirement without persisting conversation content.

-- -----------------------------------------------------------------------------
-- Monitoring summary views (owner's rights). They expose COUNTS only, so the
-- app never needs access to DQ_REJECTED_ROWS.RECORD payloads or the
-- CDC_CHANGE_LOG.CHANGE_DETAILS / hash columns.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW V_CDC_CHANGE_SUMMARY
COMMENT = 'CDC change counts per batch, table and change type (no record details)'
AS
SELECT batch_id, table_name, change_type, COUNT(*) AS change_count,
       MIN(changed_at) AS first_changed_at, MAX(changed_at) AS last_changed_at
FROM NIFTY50_DB.UTIL.CDC_CHANGE_LOG
GROUP BY batch_id, table_name, change_type;

CREATE OR REPLACE VIEW V_DQ_REJECTION_SUMMARY
COMMENT = 'Rejected row counts per batch, source table and reason (no record payloads)'
AS
SELECT batch_id, source_table, reject_reason, COUNT(*) AS rejected_rows,
       MIN(rejected_at) AS first_rejected_at, MAX(rejected_at) AS last_rejected_at
FROM NIFTY50_DB.UTIL.DQ_REJECTED_ROWS
GROUP BY batch_id, source_table, reject_reason;

-- Grants: app reads knowledge, appends logs/feedback only (no UPDATE/DELETE)
GRANT SELECT ON VIEW V_CDC_CHANGE_SUMMARY   TO ROLE NIFTY50_AI_APP;
GRANT SELECT ON VIEW V_DQ_REJECTION_SUMMARY TO ROLE NIFTY50_AI_APP;
GRANT SELECT ON TABLE AI_KNOWLEDGE_BASE    TO ROLE NIFTY50_AI_APP;
GRANT SELECT ON TABLE AI_DOCUMENT_CHUNKS   TO ROLE NIFTY50_AI_APP;
GRANT SELECT ON TABLE AI_REFRESH_AUDIT     TO ROLE NIFTY50_AI_APP;
GRANT SELECT ON TABLE AI_STAGED_DOCUMENTS  TO ROLE NIFTY50_AI_APP;
GRANT INSERT, SELECT ON TABLE AI_QUERY_LOG         TO ROLE NIFTY50_AI_APP;
GRANT INSERT, SELECT ON TABLE AI_RESPONSE_FEEDBACK TO ROLE NIFTY50_AI_APP;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA NIFTY50_DB.AI TO ROLE NIFTY50_AI_ADMIN;

SHOW TABLES IN SCHEMA NIFTY50_DB.AI;
