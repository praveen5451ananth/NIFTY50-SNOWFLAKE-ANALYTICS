-- =============================================================================
-- 04_create_document_chunks.sql
-- Purpose : (1) Parse documentation files uploaded to @AI_DOCS_STAGE into
--               AI_STAGED_DOCUMENTS (only new/changed files, detected by MD5).
--           (2) Chunk AI_KNOWLEDGE_BASE documents into AI_DOCUMENT_CHUNKS,
--               rebuilding chunks ONLY for documents whose CONTENT_HASH changed.
-- Chunking: documents <= 2000 characters (all structured summaries) stay a
--           single chunk. Longer documents are split with
--           SNOWFLAKE.CORTEX.SPLIT_TEXT_RECURSIVE_CHARACTER ('markdown' format,
--           1500 characters, 200 overlap) which prefers heading/paragraph/
--           sentence boundaries, so sentences are rarely cut.
-- Run as  : ACCOUNTADMIN or NIFTY50_AI_ADMIN, warehouse NIFTY50_WH.
-- =============================================================================
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE SCHEMA NIFTY50_DB.AI;

-- -----------------------------------------------------------------------------
-- (1) Staged documentation loader
--   .md / .markdown / .txt  -> read as UTF-8 text
--   .pdf / .docx / .pptx    -> AI_PARSE_DOCUMENT (LAYOUT mode, returns markdown)
--   anything else           -> recorded as UNSUPPORTED
-- Files removed from the stage are removed from AI_STAGED_DOCUMENTS, which in
-- turn deactivates their knowledge documents on the next sync.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE SP_LOAD_STAGED_DOCUMENTS()
RETURNS VARIANT
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
COMMENT = 'Parses new/changed files on @AI_DOCS_STAGE into AI_STAGED_DOCUMENTS'
EXECUTE AS OWNER
AS
$$
from snowflake.snowpark.files import SnowflakeFile

STAGE = "@NIFTY50_DB.AI.AI_DOCS_STAGE"
TEXT_EXT = {"md", "markdown", "txt"}
PARSE_EXT = {"pdf", "docx", "pptx"}
MAX_CHARS = 400000  # guardrail against very large files


def run(session):
    session.sql(f"ALTER STAGE {STAGE[1:]} REFRESH").collect()
    files = session.sql(
        f"SELECT relative_path, md5, size FROM DIRECTORY({STAGE})"
    ).collect()
    known = {
        r["RELATIVE_PATH"]: r["FILE_MD5"]
        for r in session.sql(
            "SELECT relative_path, file_md5 FROM NIFTY50_DB.AI.AI_STAGED_DOCUMENTS"
        ).collect()
    }
    parsed, skipped, failed = 0, 0, 0
    for f in files:
        path, md5, size = f["RELATIVE_PATH"], f["MD5"], f["SIZE"]
        if known.get(path) == md5:
            skipped += 1
            continue
        ext = path.rsplit(".", 1)[-1].lower() if "." in path else ""
        content, status, message = None, "PARSED", None
        try:
            if ext in TEXT_EXT:
                scoped = session.sql(
                    f"SELECT BUILD_SCOPED_FILE_URL({STAGE}, ?) AS u", params=[path]
                ).collect()[0]["U"]
                with SnowflakeFile.open(scoped, "r", require_scoped_url=True) as fh:
                    content = fh.read()
            elif ext in PARSE_EXT:
                content = session.sql(
                    f"SELECT AI_PARSE_DOCUMENT(TO_FILE('{STAGE}', ?), {{'mode': 'LAYOUT'}}):content::STRING AS c",
                    params=[path],
                ).collect()[0]["C"]
            else:
                status, message = "UNSUPPORTED", f"Extension .{ext} is not indexed"
            if content is not None:
                content = content[:MAX_CHARS]
        except Exception as exc:  # keep processing other files
            status, message, content = "FAILED", type(exc).__name__ + ": " + str(exc)[:300], None
            failed += 1
        session.sql(
            """
            MERGE INTO NIFTY50_DB.AI.AI_STAGED_DOCUMENTS t
            USING (SELECT ? AS relative_path, ? AS file_md5, ? AS file_size_bytes,
                          ? AS content, ? AS parse_status, ? AS parse_message) s
            ON t.relative_path = s.relative_path
            WHEN MATCHED THEN UPDATE SET file_md5 = s.file_md5, file_size_bytes = s.file_size_bytes,
                 content = s.content, parse_status = s.parse_status, parse_message = s.parse_message,
                 parsed_at = CURRENT_TIMESTAMP()
            WHEN NOT MATCHED THEN INSERT (relative_path, file_md5, file_size_bytes, content, parse_status, parse_message)
                 VALUES (s.relative_path, s.file_md5, s.file_size_bytes, s.content, s.parse_status, s.parse_message)
            """,
            params=[path, md5, size, content, status, message],
        ).collect()
        if status == "PARSED":
            parsed += 1
    current = [f["RELATIVE_PATH"] for f in files]
    removed = 0
    for path in set(known) - set(current):
        session.sql(
            "DELETE FROM NIFTY50_DB.AI.AI_STAGED_DOCUMENTS WHERE relative_path = ?", params=[path]
        ).collect()
        removed += 1
    return {"files_on_stage": len(files), "parsed": parsed, "unchanged": skipped,
            "failed": failed, "removed": removed}
$$;

-- -----------------------------------------------------------------------------
-- (2) Incremental chunk builder
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE SP_BUILD_DOCUMENT_CHUNKS()
RETURNS VARIANT
LANGUAGE SQL
COMMENT = 'Rebuilds AI_DOCUMENT_CHUNKS only for new/changed/deactivated knowledge documents'
EXECUTE AS OWNER
AS
$$
DECLARE
    v_deleted  INTEGER DEFAULT 0;
    v_inserted INTEGER DEFAULT 0;
BEGIN
    -- Remove chunks of documents that changed, were deactivated or deleted
    DELETE FROM NIFTY50_DB.AI.AI_DOCUMENT_CHUNKS c
    WHERE NOT EXISTS (
        SELECT 1 FROM NIFTY50_DB.AI.AI_KNOWLEDGE_BASE k
        WHERE k.document_id = c.document_id AND k.is_active AND k.content_hash = c.content_hash
    );
    v_deleted := SQLROWCOUNT;

    -- Chunk documents that currently have no chunks
    INSERT INTO NIFTY50_DB.AI.AI_DOCUMENT_CHUNKS
        (chunk_id, document_id, chunk_index, chunk_count, chunk_text, search_text, document_type, title,
         source_schema, source_table, source_key, sector_code, company_symbol, strategy_id, as_of_date, content_hash)
    WITH pending AS (
        SELECT k.*
        FROM NIFTY50_DB.AI.AI_KNOWLEDGE_BASE k
        WHERE k.is_active
          AND NOT EXISTS (SELECT 1 FROM NIFTY50_DB.AI.AI_DOCUMENT_CHUNKS c WHERE c.document_id = k.document_id)
    ),
    pieces AS (
        SELECT p.*,
               IFF(LENGTH(p.content) <= 2000,
                   ARRAY_CONSTRUCT(p.content),
                   SNOWFLAKE.CORTEX.SPLIT_TEXT_RECURSIVE_CHARACTER(p.content, 'markdown', 1500, 200)) AS chunks
        FROM pending p
    )
    SELECT
        p.document_id || '#' || f.index,
        p.document_id,
        f.index,
        ARRAY_SIZE(p.chunks),
        f.value::STRING,
        '[' || p.document_type || '] ' || p.title || IFF(ARRAY_SIZE(p.chunks) > 1, ' (part ' || (f.index + 1) || ' of ' || ARRAY_SIZE(p.chunks) || ')', '')
            || CHAR(10) || f.value::STRING,
        p.document_type, p.title, p.source_schema, p.source_table, p.source_key,
        p.sector_code, p.company_symbol, p.strategy_id, p.as_of_date, p.content_hash
    FROM pieces p, LATERAL FLATTEN(input => p.chunks) f
    WHERE LENGTH(TRIM(f.value::STRING)) > 0;
    v_inserted := SQLROWCOUNT;

    RETURN OBJECT_CONSTRUCT('chunks_deleted', v_deleted, 'chunks_inserted', v_inserted);
END;
$$;

-- -----------------------------------------------------------------------------
-- Upload the project's existing docs (run from a terminal with Snowflake CLI):
--   snow stage copy "docs/*.md" @NIFTY50_DB.AI.AI_DOCS_STAGE/project_docs/ --overwrite
--   snow stage copy README.md   @NIFTY50_DB.AI.AI_DOCS_STAGE/project_docs/ --overwrite
-- or in Snowsight: Data > Databases > NIFTY50_DB > AI > Stages > AI_DOCS_STAGE > + Files.
-- -----------------------------------------------------------------------------
CALL SP_LOAD_STAGED_DOCUMENTS();
CALL SP_SYNC_KNOWLEDGE_BASE();
CALL SP_BUILD_DOCUMENT_CHUNKS();

-- Validation
SELECT document_type, COUNT(DISTINCT document_id) AS documents, COUNT(*) AS chunks,
       ROUND(AVG(LENGTH(chunk_text))) AS avg_chars, MAX(LENGTH(chunk_text)) AS max_chars
FROM AI_DOCUMENT_CHUNKS GROUP BY 1 ORDER BY 1;

-- Must return 0 rows: no duplicate chunks, no orphan/stale chunks
SELECT chunk_id, COUNT(*) FROM AI_DOCUMENT_CHUNKS GROUP BY 1 HAVING COUNT(*) > 1;
SELECT c.chunk_id FROM AI_DOCUMENT_CHUNKS c
LEFT JOIN AI_KNOWLEDGE_BASE k ON k.document_id = c.document_id AND k.content_hash = c.content_hash AND k.is_active
WHERE k.document_id IS NULL;
