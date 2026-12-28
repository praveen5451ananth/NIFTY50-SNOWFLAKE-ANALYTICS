-- =============================================================================
-- 07_create_ai_refresh_procedure.sql
-- Purpose : One idempotent entry point that refreshes the AI layer after the
--           existing pipeline has published CLEAN / ANALYTICS / STRATEGY data.
--
--   1. Parse new/changed files on @AI_DOCS_STAGE      (SP_LOAD_STAGED_DOCUMENTS)
--   2. Regenerate knowledge documents; MERGE by hash  (SP_SYNC_KNOWLEDGE_BASE)
--   3. Re-chunk ONLY changed documents                (SP_BUILD_DOCUMENT_CHUNKS)
--   4. If chunks changed, ask Cortex Search to refresh now (otherwise TARGET_LAG)
--   5. Advance the AI-owned stream offset and write AI_REFRESH_AUDIT
--
-- Why hashes instead of "dates > watermark": a historical price correction
-- changes ANALYTICS/STRATEGY values for old dates. The regenerated document
-- text then differs -> new CONTENT_HASH -> that document is re-chunked, even
-- though its business date is older than the watermark.
--
-- Stream rule: production streams (RAW.*_STREAM, CLEAN.*_STREAM) are never
-- read here. AI_BATCH_AUDIT_STREAM is a dedicated stream with its own offset,
-- used only to detect "a batch finished since the last AI refresh".
-- Run as  : ACCOUNTADMIN or NIFTY50_AI_ADMIN.
-- =============================================================================
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE SCHEMA NIFTY50_DB.AI;

-- Dedicated CDC consumer for the AI layer (independent offset)
CREATE STREAM IF NOT EXISTS AI_BATCH_AUDIT_STREAM
  ON TABLE NIFTY50_DB.UTIL.BATCH_AUDIT
  SHOW_INITIAL_ROWS = FALSE
  COMMENT = 'AI-layer-only stream: signals that pipeline batches changed since the last AI refresh';

CREATE OR REPLACE PROCEDURE SP_REFRESH_AI_LAYER(P_TRIGGERED_BY STRING DEFAULT 'MANUAL')
RETURNS VARIANT
LANGUAGE SQL
COMMENT = 'Idempotent incremental refresh of the NIFTY50 AI knowledge base, chunks and search index'
EXECUTE AS OWNER
AS
$$
DECLARE
    v_refresh_id STRING DEFAULT UUID_STRING();
    v_docs       VARIANT;
    v_chunks     VARIANT;
    v_files      VARIANT;
    v_batches    INTEGER DEFAULT 0;
    v_search     STRING DEFAULT 'NOT_NEEDED';
BEGIN
    INSERT INTO NIFTY50_DB.AI.AI_REFRESH_AUDIT (refresh_id, triggered_by, started_at, status)
    VALUES (:v_refresh_id, :P_TRIGGERED_BY, CURRENT_TIMESTAMP(), 'RUNNING');

    CALL NIFTY50_DB.AI.SP_LOAD_STAGED_DOCUMENTS() INTO :v_files;
    CALL NIFTY50_DB.AI.SP_SYNC_KNOWLEDGE_BASE()   INTO :v_docs;
    CALL NIFTY50_DB.AI.SP_BUILD_DOCUMENT_CHUNKS() INTO :v_chunks;

    IF (v_chunks:chunks_inserted::INTEGER + v_chunks:chunks_deleted::INTEGER > 0) THEN
        BEGIN
            ALTER CORTEX SEARCH SERVICE NIFTY50_DB.AI.NIFTY50_CORTEX_SEARCH REFRESH;
            v_search := 'REFRESH_REQUESTED';
        EXCEPTION
            WHEN OTHER THEN
                v_search := 'REFRESH_DEFERRED_TO_TARGET_LAG';
        END;
    END IF;

    -- Consume the AI-owned stream (a DML read advances only this stream's offset)
    CREATE OR REPLACE TEMPORARY TABLE TMP_AI_STREAM_CONSUMED AS
    SELECT batch_id, batch_status, METADATA$ACTION AS action FROM NIFTY50_DB.AI.AI_BATCH_AUDIT_STREAM;
    SELECT COUNT(DISTINCT batch_id) INTO :v_batches FROM TMP_AI_STREAM_CONSUMED;

    UPDATE NIFTY50_DB.AI.AI_REFRESH_AUDIT
       SET ended_at = CURRENT_TIMESTAMP(), status = 'SUCCESS',
           docs_inserted = :v_docs:docs_inserted::INTEGER, docs_updated = :v_docs:docs_updated::INTEGER,
           docs_deactivated = :v_docs:docs_deactivated::INTEGER,
           chunks_deleted = :v_chunks:chunks_deleted::INTEGER, chunks_inserted = :v_chunks:chunks_inserted::INTEGER,
           message = 'batches_seen=' || :v_batches || '; search=' || :v_search || '; files=' || TO_JSON(:v_files)
     WHERE refresh_id = :v_refresh_id;

    RETURN OBJECT_CONSTRUCT('refresh_id', v_refresh_id, 'files', v_files, 'documents', v_docs,
                            'chunks', v_chunks, 'batches_seen', v_batches, 'search', v_search);
EXCEPTION
    WHEN OTHER THEN
        UPDATE NIFTY50_DB.AI.AI_REFRESH_AUDIT
           SET ended_at = CURRENT_TIMESTAMP(), status = 'FAILED', message = LEFT(:SQLERRM, 1000)
         WHERE refresh_id = :v_refresh_id;
        RAISE;
END;
$$;

-- Manual run (safe to repeat; a second run reports 0 changes)
CALL SP_REFRESH_AI_LAYER('MANUAL');
CALL SP_REFRESH_AI_LAYER('MANUAL_IDEMPOTENCY_CHECK');

SELECT * FROM AI_REFRESH_AUDIT ORDER BY started_at DESC LIMIT 5;
