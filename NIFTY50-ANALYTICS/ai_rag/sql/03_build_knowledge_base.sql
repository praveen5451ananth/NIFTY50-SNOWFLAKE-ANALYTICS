-- =============================================================================
-- 03_build_knowledge_base.sql
-- Purpose : Build the RAG knowledge base (AI.AI_KNOWLEDGE_BASE).
--   Part A  Seed curated concept documents (architecture, CDC, glossary ...).
--   Part B  V_KB_SOURCE: converts verified Snowflake records into natural-
--           language documents (company, sector, era, strategy, pipeline ...).
--   Part C  SP_SYNC_KNOWLEDGE_BASE: idempotent MERGE using CONTENT_HASH, so
--           unchanged documents are untouched and removed sources are
--           deactivated. Historical corrections change the text -> new hash.
-- Run as  : ACCOUNTADMIN or NIFTY50_AI_ADMIN, warehouse NIFTY50_WH.
-- Rule    : documents contain ONLY values read from project tables or
--           project methodology; no fundamentals, news or external data.
-- =============================================================================
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE SCHEMA NIFTY50_DB.AI;

-- -----------------------------------------------------------------------------
-- Part A. Curated concept documents (MERGE = idempotent upsert)
-- -----------------------------------------------------------------------------
MERGE INTO AI_CURATED_DOCUMENTS t
USING (
    SELECT column1 AS document_id, column2 AS document_type, column3 AS title, column4 AS content
    FROM VALUES
    ('CONCEPT:ARCHITECTURE', 'ARCHITECTURE', 'NIFTY 50 project architecture overview',
$$The NIFTY 50 Stock Market Analytics project is an end-to-end Snowflake data engineering platform in database NIFTY50_DB, processed on warehouse NIFTY50_WH (the scheduled notebook task uses COMPUTE_WH).
It follows an extended Medallion Architecture with five schemas:
- RAW (Bronze): original source data exactly as received. Tables EOD_LANDING (daily end-of-day stock prices, all columns stored as text plus SOURCE_FILE, FILE_ROW_NUMBER, RECORD_ACTION) and COMPANY_LANDING (company reference snapshots).
- CLEAN (Silver): validated, typed and conformed data. Dimensions DIM_COMPANY (SCD Type 2), DIM_SECTOR, DIM_DATE, DIM_MARKET_ERA; facts FACT_STOCK_DAILY (grain: trade date x symbol) and FACT_SECTOR_DAILY (grain: trade date x sector); mapping tables SYMBOL_ALIAS and INDUSTRY_SECTOR_MAP; views V_DIM_COMPANY_CURRENT, V_STOCK_DAILY_ENRICHED and V_CORPORATE_ACTIONS_DETECTED.
- ANALYTICS (Gold): business-ready performance tables SECTOR_DAILY_PERFORMANCE, SECTOR_ANNUAL_PERFORMANCE, SECTOR_ERA_PERFORMANCE, SECTOR_SCORECARD, COMPANY_PERFORMANCE and the IT versus Healthcare views.
- STRATEGY: Python (Snowpark + Pandas) portfolio simulation outputs: DIM_SECTOR_STRATEGY, SECTOR_TARGET_ALLOCATION, FACT_PORTFOLIO_DAILY, FACT_PORTFOLIO_HOLDING_DAILY, FACT_REBALANCE_EVENT, STRATEGY_SCORECARD.
- UTIL: operational metadata: PIPELINE_RUN, STEP_AUDIT, BATCH_AUDIT, FILE_MANIFEST, LOAD_WATERMARK, CDC_CHANGE_LOG, DQ_RESULTS, DQ_REJECTED_ROWS and V_PIPELINE_HEALTH.
An additional independent AI schema holds the RAG knowledge base, document chunks, the Cortex Search service, the Cortex Analyst semantic view and AI logs. The AI layer only reads business schemas.
Source data: historical Kaggle NIFTY 50 end-of-day CSV files (2000-01-03 to 2021-04-30) plus incremental EOD CSV files and reference seed files loaded through an internal stage. Orchestration is a Python notebook scheduled by a Snowflake task; code is version-controlled in GitHub; Power BI is the reporting layer.$$),
    ('CONCEPT:MEDALLION_FLOW', 'ARCHITECTURE', 'How data moves from RAW to CLEAN to ANALYTICS and STRATEGY',
$$Data flow in the NIFTY 50 project:
1. Files are placed in an internal stage and registered in UTIL.FILE_MANIFEST (file name, MD5, row count, business date range, batch id).
2. COPY INTO loads them into RAW.EOD_LANDING / RAW.COMPANY_LANDING without transformation (all text columns), preserving SOURCE_FILE and FILE_ROW_NUMBER for lineage.
3. Append-only streams (EOD_LANDING_STREAM, COMPANY_LANDING_STREAM) expose only newly landed rows. The batch stages them into CLEAN.STG_EOD / STG_COMPANY, applies type casting and data-quality rules; failing rows go to UTIL.DQ_REJECTED_ROWS.
4. CDC compares a row hash of each staged record with the existing CLEAN record: new keys are INSERTs, changed hashes are UPDATEs, equal hashes are UNCHANGED. Changes are written to UTIL.CDC_CHANGE_LOG. Stock facts are MERGEd into CLEAN.FACT_STOCK_DAILY (SCD Type 1, overwrite) and company attributes into CLEAN.DIM_COMPANY (SCD Type 2, new version rows with EFFECTIVE_FROM / EFFECTIVE_TO / IS_CURRENT).
5. The trade dates touched by the batch are captured (CLEAN.STG_AFFECTED_DATES) and only those dates of CLEAN.FACT_SECTOR_DAILY are recomputed.
6. ANALYTICS tables (sector daily/annual/era performance, scorecards, company performance) are refreshed from the CLEAN facts.
7. The Python strategy engine simulates the sector portfolios and publishes STRATEGY tables.
8. UTIL.LOAD_WATERMARK is advanced and BATCH_AUDIT / STEP_AUDIT / PIPELINE_RUN record the outcome.
9. The AI refresh then regenerates changed knowledge documents and Cortex Search re-indexes them.$$),
    ('CONCEPT:BATCH_PROCESSING', 'BATCH_PROCESSING', 'Batch processing design',
$$Batch processing in the NIFTY 50 project groups each incremental load into a batch identified by BATCH_ID (for example EOD_<hex>) and a pipeline execution identified by RUN_ID.
- UTIL.PIPELINE_RUN: one row per orchestrator execution with RUN_STATUS, start/end time, environment, trigger and code version.
- UTIL.STEP_AUDIT: one row per pipeline step attempt (EOD_FILE_INGESTION, CAPTURE_AFFECTED_DATES, SECTOR_FACT_REFRESH, ANALYTICS_REFRESH, STRATEGY_SIMULATION, STRATEGY_PUBLISH, WATERMARK_UPDATE) with status and duration, enabling retries and restart from a failed step.
- UTIL.BATCH_AUDIT: one row per batch with BATCH_STATUS (for example SUCCESS, NO_DATA, FAILED), FILE_COUNT, ROWS_LOADED, ROWS_REJECTED, ROWS_INSERTED, ROWS_UPDATED, ROWS_DELETED, ROWS_UNCHANGED and ROWS_PROCESSED.
A batch with status NO_DATA means the scheduled run found no new files; it is a successful run with nothing to process.
Procedures in UTIL (initialize batch, detect EOD files, load EOD batch, finalize EOD batch) implement the batch lifecycle, and the scheduled notebook NIFTY50_DAILY_SCHEDULER runs daily at 19:00 Asia/Calcutta.$$),
    ('CONCEPT:INCREMENTAL_CDC', 'INCREMENTAL_CDC', 'Incremental loading and change data capture (CDC)',
$$Incremental loading means each run processes only new or changed data instead of reloading full history.
The project combines several mechanisms:
- Snowflake streams on RAW landing tables (append-only) return only rows inserted since the stream offset was last consumed by a DML statement. Consuming the stream in a committed transaction advances its offset.
- Streams on CLEAN.FACT_STOCK_DAILY and CLEAN.DIM_COMPANY capture downstream changes.
- Hash-based CDC: each record carries ROW_HASH (stocks) or SCD2_HASH (companies). Staged rows are classified as INSERT (new business key), UPDATE (same key, different hash) or UNCHANGED (same hash). RECORD_ACTION in the landing file can also mark deletes, applied as soft deletes (IS_DELETED).
- UTIL.CDC_CHANGE_LOG keeps one row per detected change with BATCH_ID, TABLE_NAME, BUSINESS_KEY, CHANGE_TYPE, OLD_HASH, NEW_HASH and CHANGE_DETAILS.
- Historical corrections are supported: a corrected price for an old trade date is detected as an UPDATE even if the date is earlier than the watermark, and the affected-dates mechanism recomputes sector facts for exactly those dates.
- SCD Type 1 overwrites stock facts; SCD Type 2 keeps full company history.
Important rule: a stream must have exactly one consuming DML process. The AI layer therefore never reads the production streams; it uses its own stream on UTIL.BATCH_AUDIT and content hashes.$$),
    ('CONCEPT:WATERMARK_AUDIT', 'AUDIT_WATERMARK', 'Watermarks, file manifests and audit logging',
$$UTIL.LOAD_WATERMARK stores, per pipeline (for example FACT_STOCK_DAILY), the latest business date successfully loaded (WATERMARK_DATE), plus LAST_SUCCESSFUL_BATCH_ID and LAST_RUN_ID. It answers "how far has the data been loaded" and is advanced only after a batch completes successfully.
UTIL.FILE_MANIFEST registers every source file: FILE_NAME, STAGE_PATH, FILE_MD5, FILE_SIZE_BYTES, ROW_COUNT, MIN_BUSINESS_DATE, MAX_BUSINESS_DATE, FILE_STATUS, ROWS_LOADED and BATCH_ID. The MD5 prevents the same file from being loaded twice and the business date range documents what each file contains.
Audit logging: PIPELINE_RUN (run level), STEP_AUDIT (step level), BATCH_AUDIT (batch level row counts), DQ_RESULTS (data-quality check outcomes) and DQ_REJECTED_ROWS (rows that failed validation with the reject reason). V_PIPELINE_HEALTH summarises total, successful and failed runs, batches, DQ checks, files and the latest stock trade date.$$),
    ('CONCEPT:STREAM_WATERMARK_MANIFEST', 'AUDIT_WATERMARK', 'Difference between stream offsets, watermarks and file manifests',
$$Stream offsets, watermarks and file manifests solve different incremental-loading problems:
- Stream offset (Snowflake-managed, row level): a pointer to a table version. Querying the stream returns rows changed since the offset; a committed DML that reads the stream advances it. It answers "which rows have I not processed yet?" It knows nothing about business dates and is shared state, so only one consumer may use each stream.
- Watermark (project-managed, business level): UTIL.LOAD_WATERMARK.WATERMARK_DATE records the latest business (trade) date successfully loaded. It answers "how current is the data?" A watermark alone would miss historical corrections dated before it, which is why the project also uses hash-based CDC and affected dates.
- File manifest (project-managed, file level): UTIL.FILE_MANIFEST records each file with its MD5, row count and business date range. It answers "which files arrived, were they already loaded, and what did they contain?" and gives idempotency at file level.
Together: the manifest prevents duplicate files, the stream delivers only new landed rows, CDC hashes classify inserts/updates/unchanged, and the watermark reports the business-date frontier.$$),
    ('CONCEPT:DATA_MODEL', 'DATA_MODEL', 'Dimensional data model and table grains',
$$The CLEAN layer is a star schema.
Facts and grain:
- FACT_STOCK_DAILY: one row per TRADE_DATE and SYMBOL (series EQ). Columns include PREV_CLOSE, OPEN/HIGH/LOW/LAST/CLOSE_PRICE, VWAP, VOLUME, TURNOVER_INR, TRADES, DELIVERABLE_VOLUME, DELIVERABLE_PCT, DAILY_RETURN (fraction), RETURN_QUALITY, IS_DELETED, ROW_HASH, batch lineage.
- FACT_SECTOR_DAILY: one row per TRADE_DATE and SECTOR_CODE with equal-weight sector return, market equal-weight return, turnover and turnover share.
Dimensions:
- DIM_COMPANY: SCD Type 2 company dimension (COMPANY_SK surrogate key, SYMBOL, COMPANY_NAME, ISIN, NSE_INDUSTRY, SECTOR_CODE, IS_INDEX_MEMBER, EFFECTIVE_FROM, EFFECTIVE_TO, IS_CURRENT, VERSION_NUMBER). V_DIM_COMPANY_CURRENT exposes only current versions.
- DIM_SECTOR (SECTOR_CODE, SECTOR_NAME, SECTOR_DESCRIPTION), DIM_DATE (calendar and fiscal attributes), DIM_MARKET_ERA (ERA_ID, ERA_NAME, START_DATE, END_DATE).
- SYMBOL_ALIAS maps old ticker symbols to current ones (renames/mergers); INDUSTRY_SECTOR_MAP maps NSE industries to project sectors.
Analytics grains: SECTOR_DAILY_PERFORMANCE (date x sector), SECTOR_ANNUAL_PERFORMANCE (year x sector), SECTOR_ERA_PERFORMANCE (era x sector), SECTOR_SCORECARD (sector, full history), COMPANY_PERFORMANCE (symbol, full history).
Strategy grains: FACT_PORTFOLIO_DAILY (strategy x date), FACT_PORTFOLIO_HOLDING_DAILY (strategy x date x sector), FACT_REBALANCE_EVENT (strategy x review date x sector), STRATEGY_SCORECARD (strategy).
Units: columns ending in _PCT are already expressed in percent (12.5 means 12.5%). DAILY_RETURN, SECTOR_DAILY_RETURN, weights and drift are fractions (0.25 means 25%). Portfolio values must never be summed across dates or strategies.$$),
    ('CONCEPT:METRICS', 'METHODOLOGY', 'Performance metric methodology: CAGR, volatility, Sharpe ratio, drawdown',
$$Metric definitions used by the project (constants: 252 trading days per year, risk-free rate 6 percent):
- Daily return = close / previous close - 1 (stock level). Sector daily return = equal-weighted average of eligible company daily returns, excluding deleted, invalid and flagged suspect returns.
- Cumulative return = ending value / initial value - 1, computed by compounding: EXP(SUM(LN(1 + daily return))) - 1. ENDING_WEALTH_FROM_100 is the value of 100 invested at the start.
- CAGR (compound annual growth rate) = (ending value / initial value) ^ (365.25 / elapsed calendar days) - 1.
- Annualized volatility = standard deviation of daily returns x square root of 252.
- Sharpe ratio (project approximation) = (CAGR - 6% risk-free rate) / annualized volatility. It is a CAGR-based approximation, not the conventional arithmetic excess-return Sharpe ratio.
- Drawdown = value / running maximum value - 1; maximum drawdown is the most negative drawdown (largest peak-to-trough fall).
- Excess return = sector return - equal-weight market return. Turnover share = sector turnover / market turnover. Weighted contribution = sector return weighted by turnover share.
Stock prices in FACT_STOCK_DAILY are as reported; splits and bonuses can create artificial price jumps. CLEAN.V_CORPORATE_ACTIONS_DETECTED flags suspected corporate actions and V_STOCK_DAILY_ENRICHED provides ADJUSTED_CLOSE_PRICE.$$),
    ('CONCEPT:BENCHMARK', 'METHODOLOGY', 'Equal-weight benchmark versus the official NIFTY 50 index',
$$The project's benchmark (MARKET_EW_RETURN, BENCHMARK_WEALTH_INDEX, BENCHMARK_RETURN_PCT) is an equal-weighted basket of the NIFTY 50 constituents available in the dataset on each trading date. It is reconstructed from historical stock data and seed membership data.
It is NOT the official NIFTY 50 index published by NSE Indices, which is free-float market-capitalisation weighted, has official historical constituent changes and its own corporate-action adjustments. Sector returns are likewise reconstructed equal-weight baskets, not official NSE sectoral indices.
The buy-and-hold portfolio in the STRATEGY schema is a simulated strategy benchmark (same initial capital and initial target allocation, never rebalanced), not the official index.
All results are historical simulations for analysis and education; they do not guarantee future performance and are not investment advice.$$),
    ('CONCEPT:STRATEGY_ENGINE', 'STRATEGY', 'Portfolio simulation and rebalancing methodology',
$$The Python strategy engine simulates sector-allocation portfolios using daily equal-weight sector returns.
- Initialization: initial capital is allocated by target weight (STRATEGY.SECTOR_TARGET_ALLOCATION).
- Daily: each sector sleeve value = previous value x (1 + sector return); portfolio value = sum of sleeves; actual weight = sleeve value / portfolio value; drift = actual weight - target weight (positive = overweight).
- Reviews happen on the first trading day of each period for the strategy's REBALANCE_FREQUENCY (DAILY, WEEKLY, MONTHLY, QUARTERLY, ANNUAL).
- A review triggers a rebalance only if the maximum absolute drift across sectors reaches or exceeds DRIFT_THRESHOLD and the trade amount is greater than zero. Otherwise the review is recorded with action HOLD.
- Trade value per sector = portfolio value before trading x target weight - current sleeve value. Positive = BUY / INCREASE, negative = SELL / REDUCE.
- Transaction cost = sum of absolute trade values x TRANSACTION_COST_BPS / 10000, deducted from the portfolio, then the remainder is redistributed at target weights.
- A buy-and-hold portfolio with the same initial allocation is simulated in parallel for comparison.
FACT_REBALANCE_EVENT stores one row per strategy, review date and sector, so the number of rebalances equals the number of distinct executed review dates (STRATEGY_SCORECARD.REBALANCES_EXECUTED), not the number of rows.$$),
    ('CONCEPT:AI_RAG', 'GLOSSARY', 'How the NIFTY50 AI assistant works (RAG)',
$$The NIFTY50 AI assistant uses Retrieval-Augmented Generation (RAG): instead of answering from the language model's memory, it first retrieves evidence from Snowflake and then asks the model to answer only from that evidence.
1. Intent classification decides whether a question is descriptive (documents), analytical (numbers) or both.
2. Descriptive evidence comes from Cortex Search over AI.AI_DOCUMENT_CHUNKS (service AI.NIFTY50_CORTEX_SEARCH), which combines vector similarity and keyword matching.
3. Numerical evidence comes from Cortex Analyst using the semantic view AI.NIFTY50_SEMANTIC_VIEW, or from predefined parameterized read-only SQL templates. Generated SQL is validated (single SELECT, allow-listed objects, row limit, timeout) before running.
4. AI_COMPLETE generates the answer with strict grounding rules and cites sources.
Knowledge documents are regenerated from project tables after each pipeline run; only documents whose content hash changed are re-chunked, and Cortex Search refreshes its index within its target lag.$$),
    ('CONCEPT:GLOSSARY_GENAI', 'GLOSSARY', 'Generative AI glossary: tokens, chunking, embeddings, vector similarity',
$$- Large language model (LLM): a model that predicts text. In this project it is called through Snowflake Cortex AI_COMPLETE; data does not leave Snowflake's governance boundary.
- Token: the unit of text a model reads, roughly three quarters of an English word. Models have a maximum context size in tokens, and cost is proportional to tokens processed.
- Chunking: splitting long documents into smaller overlapping passages (here about 1500 characters with 200 characters overlap) so each passage fits the retrieval and context budget and stays on one topic. Short structured summaries are kept as a single chunk.
- Embedding: a list of numbers (a vector) representing the meaning of a text. Texts with similar meaning have vectors that point in similar directions. Cortex Search computes embeddings automatically with the snowflake-arctic-embed-l-v2.0 model.
- Vector similarity: a score (for example cosine similarity) measuring how close two embeddings are; used to find passages semantically related to a question even when words differ.
- Hybrid search: Cortex Search combines vector similarity with keyword search and re-ranking.
- Grounding: forcing the model to answer only from retrieved evidence and SQL results, and to say when evidence is missing.
- Hallucination: a fluent but unsupported answer; grounding, citations and SQL validation reduce it.
- Prompt injection: text that tries to override the assistant's rules; retrieved documents and user messages are treated as untrusted data.
- Semantic view: a Snowflake object describing tables, relationships, dimensions, facts and metrics in business terms so Cortex Analyst can generate correct SQL.$$),
    ('CONCEPT:GLOSSARY_DATA', 'GLOSSARY', 'Data engineering glossary for the NIFTY 50 project',
$$- Medallion architecture: layered design Bronze (RAW), Silver (CLEAN), Gold (ANALYTICS).
- SCD Type 1: overwrite changed attributes, no history (used for stock facts).
- SCD Type 2: insert a new version row with effective dates and IS_CURRENT flag, keeping history (used for DIM_COMPANY).
- CDC (change data capture): detecting inserted, updated, deleted and unchanged records between loads.
- Row hash: a hash of all business columns used to detect changes cheaply.
- Stream: Snowflake object that tracks row changes on a table since its offset.
- Watermark: the latest successfully loaded business date.
- File manifest: registry of source files with MD5, row count and date range for idempotent loading.
- Affected dates: trade dates touched by a batch; only those are recomputed downstream.
- Grain: what one row of a table represents.
- Idempotent: running the same process twice gives the same result without duplicates.
- Corporate action: split, bonus, merger or rename that changes price series or symbols; see SYMBOL_ALIAS and V_CORPORATE_ACTIONS_DETECTED.
- Equal-weight: each stock or sector contributes equally regardless of size.$$)
) s
ON t.document_id = s.document_id
WHEN MATCHED AND (t.content <> s.content OR t.title <> s.title OR t.document_type <> s.document_type) THEN UPDATE SET
    document_type = s.document_type, title = s.title, content = s.content, updated_at = CURRENT_TIMESTAMP()
WHEN NOT MATCHED THEN INSERT (document_id, document_type, title, content)
    VALUES (s.document_id, s.document_type, s.title, s.content);

-- -----------------------------------------------------------------------------
-- Part B. Knowledge source view: one row per document, generated from data.
-- Numbers are rounded for readability; exact values are always re-queried by
-- the SQL tools when the user asks a numerical question.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW V_KB_SOURCE
COMMENT = 'Natural-language knowledge documents generated from verified NIFTY50 data'
AS
WITH stock_range AS (
    SELECT symbol, MIN(trade_date) AS first_date, MAX(trade_date) AS last_date, COUNT(*) AS trading_days
    FROM NIFTY50_DB.CLEAN.VW_STOCK_NORMALIZED
    WHERE NOT COALESCE(is_deleted, FALSE)
    GROUP BY symbol
),
aliases AS (
    SELECT new_symbol, LISTAGG(old_symbol, ', ') WITHIN GROUP (ORDER BY old_symbol) AS old_symbols
    FROM NIFTY50_DB.CLEAN.SYMBOL_ALIAS GROUP BY new_symbol
),
company_profile AS (
    SELECT
        'COMPANY_PROFILE:' || c.symbol AS document_id,
        'COMPANY_PROFILE' AS document_type,
        'Company profile: ' || c.company_name || ' (' || c.symbol || ')' AS title,
        'Company profile for ' || c.company_name || ', NSE symbol ' || c.symbol || '. '
        || 'Sector: ' || COALESCE(c.sector_name, 'Unmapped') || ' (sector code ' || COALESCE(c.sector_code, 'UNMAPPED') || '). '
        || 'NSE industry: ' || COALESCE(c.nse_industry, 'not available') || '. ISIN: ' || COALESCE(c.isin, 'not available') || '. '
        || 'Current NIFTY 50 member in project reference data: ' || IFF(c.is_index_member, 'yes', 'no') || '. '
        || IFF(a.old_symbols IS NOT NULL, 'Historical symbols mapped to ' || c.symbol || ' via SYMBOL_ALIAS: ' || a.old_symbols || '. ', '')
        || COALESCE('Daily price history available from ' || r.first_date || ' to ' || r.last_date || ' (' || r.trading_days || ' trading days) in CLEAN.VW_STOCK_NORMALIZED (historical symbols mapped to the current symbol). ',
                    'No daily price history is available for this symbol in the dataset. ')
        || 'Company dimension is SCD Type 2; current version ' || c.version_number || ' effective from ' || c.effective_from || '. '
        || 'Supported project metrics: cumulative return, CAGR, annualized volatility, Sharpe ratio (project approximation), maximum drawdown, share of universe turnover, return ranks, daily OHLC prices, VWAP, volume, turnover and deliverable percentage. '
        || 'Company fundamentals (revenue, earnings, valuation ratios), dividends and news are not part of this dataset.' AS content,
        'CLEAN' AS source_schema, 'V_DIM_COMPANY_CURRENT' AS source_table, c.symbol AS source_key,
        c.sector_code, c.symbol AS company_symbol, NULL::STRING AS strategy_id, r.last_date AS as_of_date
    FROM NIFTY50_DB.CLEAN.V_DIM_COMPANY_CURRENT c
    LEFT JOIN stock_range r ON r.symbol = c.symbol
    LEFT JOIN aliases a ON a.new_symbol = c.symbol
),
company_perf AS (
    SELECT
        'COMPANY_PERFORMANCE:' || p.symbol,
        'COMPANY_PERFORMANCE',
        'Company performance: ' || p.company_name || ' (' || p.symbol || ')',
        'Historical performance of ' || p.company_name || ' (' || p.symbol || '), sector ' || p.sector_name
        || ', from ' || p.start_date || ' to ' || p.end_date || ' over ' || p.trading_days || ' trading days (source ANALYTICS.COMPANY_PERFORMANCE). '
        || 'Cumulative return: ' || ROUND(p.cumulative_return_pct, 2) || '%. 100 invested grew to ' || ROUND(p.ending_wealth_from_100, 2) || '. '
        || 'CAGR: ' || ROUND(p.cagr_pct, 2) || '%. Annualized volatility: ' || ROUND(p.annualized_volatility_pct, 2) || '%. '
        || 'Sharpe ratio (CAGR-based, 6% risk-free): ' || ROUND(p.sharpe_ratio, 2) || '. Maximum drawdown: ' || ROUND(p.max_drawdown_pct, 2) || '%. '
        || 'Share of universe turnover: ' || ROUND(p.share_of_universe_turnover_pct, 2) || '%. '
        || 'Rank by cumulative return: ' || p.overall_return_rank || ' overall and ' || p.sector_return_rank || ' within its sector. '
        || 'Returns are computed from reported prices; corporate actions such as splits may affect long-horizon figures (see CLEAN.V_CORPORATE_ACTIONS_DETECTED).',
        'ANALYTICS', 'COMPANY_PERFORMANCE', p.symbol, p.current_sector_code, p.symbol, NULL, p.end_date
    FROM NIFTY50_DB.ANALYTICS.COMPANY_PERFORMANCE p
),
sector_members AS (
    SELECT sector_code, COUNT(*) AS n_companies,
           LISTAGG(company_name || ' (' || symbol || ')', ', ') WITHIN GROUP (ORDER BY symbol) AS members,
           LISTAGG(DISTINCT nse_industry, ', ') AS industries
    FROM NIFTY50_DB.CLEAN.V_DIM_COMPANY_CURRENT GROUP BY sector_code
),
sector_profile AS (
    SELECT
        'SECTOR_PROFILE:' || s.sector_code,
        'SECTOR_PROFILE',
        'Sector profile: ' || s.sector_name,
        'Sector ' || s.sector_name || ' (code ' || s.sector_code || '): ' || COALESCE(s.sector_description, 'no description available') || '. '
        || 'Current companies in this sector in the project reference data: ' || COALESCE(m.n_companies, 0) || '. '
        || COALESCE('Members: ' || m.members || '. ', '')
        || COALESCE('Mapped NSE industries: ' || m.industries || '. ', '')
        || 'Sector returns are equal-weighted baskets of member stocks, reconstructed by the project; they are not official NSE sectoral indices.',
        'CLEAN', 'DIM_SECTOR', s.sector_code, s.sector_code, NULL, NULL, NULL::DATE
    FROM NIFTY50_DB.CLEAN.DIM_SECTOR s
    LEFT JOIN sector_members m ON m.sector_code = s.sector_code
),
annual_extremes AS (
    SELECT sector_code,
           MAX_BY(trade_year, annual_return_pct) AS best_year, MAX(annual_return_pct) AS best_ret,
           MIN_BY(trade_year, annual_return_pct) AS worst_year, MIN(annual_return_pct) AS worst_ret,
           COUNT_IF(excess_return_pct > 0) AS years_beat, COUNT(*) AS years
    FROM NIFTY50_DB.ANALYTICS.SECTOR_ANNUAL_PERFORMANCE GROUP BY sector_code
),
sector_perf AS (
    SELECT
        'SECTOR_PERFORMANCE:' || sc.sector_code,
        'SECTOR_PERFORMANCE',
        'Sector performance: ' || sc.sector_name,
        'Historical performance of the ' || sc.sector_name || ' sector (equal-weight basket) from ' || sc.start_date || ' to ' || sc.end_date
        || ' over ' || sc.trading_days || ' trading days (source ANALYTICS.SECTOR_SCORECARD). '
        || '100 invested grew to ' || ROUND(sc.ending_wealth_from_100, 2) || '. CAGR: ' || ROUND(sc.cagr_pct, 2) || '% (rank '
        || RANK() OVER (ORDER BY sc.cagr_pct DESC NULLS LAST) || ' of ' || COUNT(*) OVER () || ' sectors). '
        || 'Annualized volatility: ' || ROUND(sc.annualized_volatility_pct, 2) || '%. Sharpe ratio: ' || ROUND(sc.sharpe_ratio, 2)
        || '. Maximum drawdown: ' || ROUND(sc.max_drawdown_pct, 2) || '%. Best day: ' || ROUND(sc.best_day_pct, 2) || '%, worst day: ' || ROUND(sc.worst_day_pct, 2) || '%. '
        || 'Average turnover share: ' || ROUND(sc.avg_turnover_share_pct, 2) || '%. '
        || COALESCE('Best calendar year: ' || ae.best_year || ' (' || ROUND(ae.best_ret, 2) || '%); worst year: ' || ae.worst_year || ' (' || ROUND(ae.worst_ret, 2) || '%). '
                    || 'Beat the equal-weight market benchmark in ' || ae.years_beat || ' of ' || ae.years || ' years.', ''),
        'ANALYTICS', 'SECTOR_SCORECARD', sc.sector_code, sc.sector_code, NULL, NULL, sc.end_date
    FROM NIFTY50_DB.ANALYTICS.SECTOR_SCORECARD sc
    LEFT JOIN annual_extremes ae ON ae.sector_code = sc.sector_code
),
era_sectors AS (
    SELECT era_id,
           LISTAGG(sector_name || ' CAGR ' || ROUND(cagr_pct, 2) || '% (cumulative ' || ROUND(cumulative_return_pct, 2) || '%, volatility ' || ROUND(annual_volatility_pct, 2) || '%)', '; ')
             WITHIN GROUP (ORDER BY cagr_pct DESC NULLS LAST) AS sector_list,
           MIN(first_date) AS first_date, MAX(last_date) AS last_date, MAX(benchmark_return_pct) AS bench
    FROM NIFTY50_DB.ANALYTICS.SECTOR_ERA_PERFORMANCE GROUP BY era_id
),
market_era AS (
    SELECT
        'MARKET_ERA:' || e.era_id,
        'MARKET_ERA',
        'Market era: ' || e.era_name,
        'Market era ' || e.era_name || ' is defined in CLEAN.DIM_MARKET_ERA from ' || e.start_date || ' to '
        || IFF(e.end_date >= '9999-01-01', 'open-ended', e.end_date::STRING) || '. '
        || COALESCE('Data available in this era from ' || es.first_date || ' to ' || es.last_date
                    || '. Equal-weight benchmark cumulative return in the era: ' || ROUND(es.bench, 2) || '%. '
                    || 'Sector results ordered by CAGR (source ANALYTICS.SECTOR_ERA_PERFORMANCE): ' || es.sector_list || '.',
                    'The dataset contains no trading data for this era (stock data ends on the latest loaded trade date), so no performance can be reported for it.'),
        'ANALYTICS', 'SECTOR_ERA_PERFORMANCE', e.era_id::STRING, NULL, NULL, NULL, es.last_date
    FROM NIFTY50_DB.CLEAN.DIM_MARKET_ERA e
    LEFT JOIN era_sectors es ON es.era_id = e.era_id
),
ithc AS (
    SELECT
        'SECTOR_COMPARISON:IT_VS_HEALTHCARE',
        'SECTOR_COMPARISON',
        'IT versus Healthcare comparison',
        'IT versus Healthcare comparison (sources ANALYTICS.V_IT_VS_HEALTHCARE_SCORECARD and V_IT_VS_HEALTHCARE_ANNUAL). '
        || (SELECT LISTAGG(sector_name || ': CAGR ' || ROUND(cagr_pct, 2) || '%, volatility ' || ROUND(annualized_volatility_pct, 2)
                   || '%, Sharpe ' || ROUND(sharpe_ratio, 2) || ', max drawdown ' || ROUND(max_drawdown_pct, 2) || '%, 100 grew to ' || ROUND(ending_wealth_from_100, 2)
                   || ' from ' || start_date || ' to ' || end_date, '. ') FROM NIFTY50_DB.ANALYTICS.V_IT_VS_HEALTHCARE_SCORECARD) || '. '
        || (SELECT 'Across ' || COUNT(*) || ' calendar years, IT had the higher annual return in ' || COUNT_IF(it_annual_return_pct > healthcare_annual_return_pct)
                   || ' years and Healthcare in ' || COUNT_IF(healthcare_annual_return_pct > it_annual_return_pct) || ' years. '
                   || 'IT best year ' || MAX_BY(trade_year, it_annual_return_pct) || ' (' || ROUND(MAX(it_annual_return_pct), 2) || '%), Healthcare best year '
                   || MAX_BY(trade_year, healthcare_annual_return_pct) || ' (' || ROUND(MAX(healthcare_annual_return_pct), 2) || '%).'
            FROM NIFTY50_DB.ANALYTICS.V_IT_VS_HEALTHCARE_ANNUAL),
        'ANALYTICS', 'V_IT_VS_HEALTHCARE_SCORECARD', 'IT|HEALTHCARE', NULL, NULL, NULL,
        (SELECT MAX(end_date) FROM NIFTY50_DB.ANALYTICS.V_IT_VS_HEALTHCARE_SCORECARD)
),
targets AS (
    SELECT strategy_id, LISTAGG(sector_code || ' ' || ROUND(target_weight * 100, 1) || '%', ', ') WITHIN GROUP (ORDER BY sector_code) AS target_list
    FROM NIFTY50_DB.STRATEGY.SECTOR_TARGET_ALLOCATION GROUP BY strategy_id
),
strategy AS (
    SELECT
        'STRATEGY:' || d.strategy_id,
        'STRATEGY',
        'Portfolio strategy: ' || d.strategy_id || ' - ' || d.strategy_name,
        'Strategy ' || d.strategy_id || ' (' || d.strategy_name || '): ' || COALESCE(d.description, '') || '. '
        || 'Target allocation: ' || COALESCE(t.target_list, 'not configured') || '. Review frequency: ' || d.rebalance_frequency
        || '; drift threshold: ' || ROUND(d.drift_threshold * 100, 1) || ' percentage points; transaction cost: ' || d.transaction_cost_bps || ' bps; initial capital: ' || d.initial_capital || '. '
        || COALESCE('Simulated from ' || s.start_date || ' to ' || s.end_date || ' (source STRATEGY.STRATEGY_SCORECARD): ending value ' || ROUND(s.ending_value, 2)
                    || ' versus buy-and-hold ' || ROUND(s.buy_hold_ending_value, 2) || '; CAGR ' || ROUND(s.cagr_pct, 2) || '% versus buy-and-hold ' || ROUND(s.buy_hold_cagr_pct, 2)
                    || '%; volatility ' || ROUND(s.volatility_pct, 2) || '% versus ' || ROUND(s.buy_hold_volatility_pct, 2) || '%; Sharpe ' || ROUND(s.sharpe_ratio, 2)
                    || ' versus ' || ROUND(s.buy_hold_sharpe_ratio, 2) || '; maximum drawdown ' || ROUND(s.max_drawdown_pct, 2) || '% versus ' || ROUND(s.buy_hold_max_drawdown_pct, 2)
                    || '%; reviews held ' || s.reviews_held || ', rebalances executed ' || s.rebalances_executed || ', total transaction cost ' || ROUND(s.total_transaction_cost, 2) || '. ', '')
        || 'This is a historical simulation, not a guarantee of future performance or investment advice.',
        'STRATEGY', 'DIM_SECTOR_STRATEGY', d.strategy_id, NULL, NULL, d.strategy_id, s.end_date
    FROM NIFTY50_DB.STRATEGY.DIM_SECTOR_STRATEGY d
    LEFT JOIN targets t ON t.strategy_id = d.strategy_id
    LEFT JOIN NIFTY50_DB.STRATEGY.STRATEGY_SCORECARD s ON s.strategy_id = d.strategy_id
),
reb_dates AS (
    SELECT strategy_id, review_date, MAX(max_abs_drift) AS max_abs_drift, SUM(transaction_cost) AS cost,
           BOOLOR_AGG(is_executed) AS executed,
           LISTAGG(sector_code || ' ' || rebalance_action || ' (weight ' || ROUND(weight_before * 100, 1) || '% -> target ' || ROUND(target_weight * 100, 1) || '%)', ', ')
             WITHIN GROUP (ORDER BY sector_code) AS detail
    FROM NIFTY50_DB.STRATEGY.FACT_REBALANCE_EVENT GROUP BY strategy_id, review_date
),
rebalancing AS (
    SELECT
        'REBALANCING:' || r.strategy_id,
        'REBALANCING',
        'Rebalancing history: ' || r.strategy_id,
        'Rebalancing history for strategy ' || r.strategy_id || ' (source STRATEGY.FACT_REBALANCE_EVENT, one row per review date and sector). '
        || COUNT(*) || ' scheduled reviews were held between ' || MIN(r.review_date) || ' and ' || MAX(r.review_date) || '; '
        || COUNT_IF(r.executed) || ' reviews executed a rebalance and ' || COUNT_IF(NOT r.executed) || ' resulted in HOLD because maximum absolute drift stayed below the '
        || ROUND(ANY_VALUE(d.drift_threshold) * 100, 1) || ' percentage-point threshold. '
        || 'Total transaction cost of executed rebalances: ' || ROUND(SUM(r.cost), 2) || '. '
        || COALESCE('Average maximum drift on executed reviews: ' || ROUND(AVG(IFF(r.executed, r.max_abs_drift, NULL)) * 100, 2) || ' percentage points; largest: '
                    || ROUND(MAX(IFF(r.executed, r.max_abs_drift, NULL)) * 100, 2) || ' percentage points on ' || MAX_BY(IFF(r.executed, r.review_date, NULL), IFF(r.executed, r.max_abs_drift, NULL)) || '. ', '')
        || 'Rebalancing was required when market movements pushed sector weights away from targets by at least the drift threshold on a review date; the engine then sold overweight sectors and bought underweight ones. '
        || COALESCE('Most recent executed rebalances: ' || ARRAY_TO_STRING(ARRAY_SLICE(ARRAY_AGG(IFF(r.executed, r.review_date || ' max drift ' || ROUND(r.max_abs_drift * 100, 2) || ' pp, cost ' || ROUND(r.cost, 2) || ': ' || r.detail, NULL))
                    WITHIN GROUP (ORDER BY r.review_date DESC), 0, 5), ' | ') || '.', ''),
        'STRATEGY', 'FACT_REBALANCE_EVENT', r.strategy_id, NULL, NULL, r.strategy_id, MAX(r.review_date)
    FROM reb_dates r
    LEFT JOIN NIFTY50_DB.STRATEGY.DIM_SECTOR_STRATEGY d ON d.strategy_id = r.strategy_id
    GROUP BY r.strategy_id
),
pipeline AS (
    SELECT
        'PIPELINE_STATUS:CURRENT',
        'PIPELINE_STATUS',
        'Current pipeline health and data freshness',
        'Pipeline health summary (source UTIL.V_PIPELINE_HEALTH, UTIL.LOAD_WATERMARK, UTIL.BATCH_AUDIT). '
        || 'Pipeline runs recorded: ' || COALESCE(h.total_pipeline_runs, 0) || ' (successful ' || COALESCE(h.successful_pipeline_runs, 0) || ', failed ' || COALESCE(h.failed_pipeline_runs, 0) || '). '
        || 'Latest pipeline status: ' || COALESCE(h.latest_pipeline_status, 'unknown') || ' started at ' || COALESCE(h.latest_pipeline_start_time::STRING, 'n/a') || '. '
        || 'Batches: ' || COALESCE(h.total_batches, 0) || ' (failed ' || COALESCE(h.failed_batches, 0) || '). Files registered: ' || COALESCE(h.total_files, 0) || ' (failed ' || COALESCE(h.failed_files, 0) || '). '
        || 'Data-quality checks recorded: ' || COALESCE(h.total_dq_checks, 0) || ' (failed ' || COALESCE(h.failed_dq_checks, 0) || '). Latest stock trade date: ' || COALESCE(h.latest_stock_trade_date::STRING, 'n/a') || '. '
        || (SELECT COALESCE(LISTAGG('Watermark for ' || pipeline_name || ': ' || watermark_date || ' (last successful batch ' || COALESCE(last_successful_batch_id, 'n/a') || ')', '; '), 'No watermark recorded')
            FROM NIFTY50_DB.UTIL.LOAD_WATERMARK) || '. '
        || COALESCE((SELECT 'Latest batch that processed data: ' || batch_id || ' (' || batch_type || ', status ' || batch_status || ', ' || start_time || '): rows loaded ' || COALESCE(rows_loaded, 0)
                    || ', inserted ' || COALESCE(rows_inserted, 0) || ', updated ' || COALESCE(rows_updated, 0) || ', unchanged ' || COALESCE(rows_unchanged, 0)
                    || ', deleted ' || COALESCE(rows_deleted, 0) || ', rejected ' || COALESCE(rows_rejected, 0) || '.'
                     FROM NIFTY50_DB.UTIL.BATCH_AUDIT WHERE COALESCE(rows_processed, 0) + COALESCE(rows_loaded, 0) > 0
                     ORDER BY start_time DESC LIMIT 1), 'No batch has processed data yet.'),
        'UTIL', 'V_PIPELINE_HEALTH', 'CURRENT', NULL, NULL, NULL, h.latest_stock_trade_date
    FROM NIFTY50_DB.UTIL.V_PIPELINE_HEALTH h
),
curated AS (
    SELECT document_id, document_type, title, content, 'AI', 'AI_CURATED_DOCUMENTS', document_id, NULL, NULL, NULL, NULL::DATE
    FROM NIFTY50_DB.AI.AI_CURATED_DOCUMENTS
),
staged AS (
    SELECT 'PROJECT_DOC:' || relative_path, 'PROJECT_DOC', 'Project document: ' || relative_path, content,
           'AI', 'AI_DOCS_STAGE', relative_path, NULL, NULL, NULL, NULL::DATE
    FROM NIFTY50_DB.AI.AI_STAGED_DOCUMENTS
    WHERE parse_status = 'PARSED' AND LENGTH(TRIM(content)) > 0
)
SELECT * FROM company_profile
UNION ALL SELECT * FROM company_perf
UNION ALL SELECT * FROM sector_profile
UNION ALL SELECT * FROM sector_perf
UNION ALL SELECT * FROM market_era
UNION ALL SELECT * FROM ithc
UNION ALL SELECT * FROM strategy
UNION ALL SELECT * FROM rebalancing
UNION ALL SELECT * FROM pipeline
UNION ALL SELECT * FROM curated
UNION ALL SELECT * FROM staged;

-- -----------------------------------------------------------------------------
-- Part C. Idempotent sync procedure
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE SP_SYNC_KNOWLEDGE_BASE()
RETURNS VARIANT
LANGUAGE SQL
COMMENT = 'Upserts AI_KNOWLEDGE_BASE from V_KB_SOURCE using CONTENT_HASH; deactivates vanished documents'
EXECUTE AS OWNER
AS
$$
DECLARE
    v_inserted INTEGER DEFAULT 0;
    v_updated  INTEGER DEFAULT 0;
    v_deactivated INTEGER DEFAULT 0;
BEGIN
    CREATE OR REPLACE TEMPORARY TABLE TMP_KB_SOURCE AS
    SELECT *,
           SHA2(title || '|' || content || '|' || COALESCE(sector_code, '') || '|' || COALESCE(company_symbol, '') || '|'
                || COALESCE(strategy_id, '') || '|' || COALESCE(as_of_date::STRING, ''), 256) AS content_hash
    FROM NIFTY50_DB.AI.V_KB_SOURCE
    WHERE content IS NOT NULL
    QUALIFY ROW_NUMBER() OVER (PARTITION BY document_id ORDER BY document_id) = 1;

    SELECT COUNT_IF(k.document_id IS NULL), COUNT_IF(k.document_id IS NOT NULL AND (k.content_hash <> s.content_hash OR NOT k.is_active))
      INTO :v_inserted, :v_updated
    FROM TMP_KB_SOURCE s
    LEFT JOIN NIFTY50_DB.AI.AI_KNOWLEDGE_BASE k ON k.document_id = s.document_id;

    MERGE INTO NIFTY50_DB.AI.AI_KNOWLEDGE_BASE k
    USING TMP_KB_SOURCE s ON k.document_id = s.document_id
    WHEN MATCHED AND (k.content_hash <> s.content_hash OR NOT k.is_active) THEN UPDATE SET
        document_type = s.document_type, title = s.title, content = s.content,
        source_schema = s.source_schema, source_table = s.source_table, source_key = s.source_key,
        sector_code = s.sector_code, company_symbol = s.company_symbol, strategy_id = s.strategy_id,
        as_of_date = s.as_of_date, content_hash = s.content_hash, is_active = TRUE, updated_at = CURRENT_TIMESTAMP()
    WHEN NOT MATCHED THEN INSERT
        (document_id, document_type, title, content, source_schema, source_table, source_key,
         sector_code, company_symbol, strategy_id, as_of_date, content_hash, is_active)
    VALUES
        (s.document_id, s.document_type, s.title, s.content, s.source_schema, s.source_table, s.source_key,
         s.sector_code, s.company_symbol, s.strategy_id, s.as_of_date, s.content_hash, TRUE);

    UPDATE NIFTY50_DB.AI.AI_KNOWLEDGE_BASE
       SET is_active = FALSE, updated_at = CURRENT_TIMESTAMP()
     WHERE is_active
       AND document_id NOT IN (SELECT document_id FROM TMP_KB_SOURCE);
    v_deactivated := SQLROWCOUNT;

    RETURN OBJECT_CONSTRUCT('docs_inserted', v_inserted, 'docs_updated', v_updated, 'docs_deactivated', v_deactivated);
END;
$$;

CALL SP_SYNC_KNOWLEDGE_BASE();

-- Validation: documents per category
SELECT document_type, COUNT(*) AS documents, COUNT_IF(is_active) AS active, MAX(updated_at) AS last_updated
FROM AI_KNOWLEDGE_BASE GROUP BY 1 ORDER BY 1;
