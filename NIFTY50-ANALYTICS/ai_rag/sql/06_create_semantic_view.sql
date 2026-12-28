-- =============================================================================
-- 06_create_semantic_view.sql
-- Purpose : Semantic view used by Cortex Analyst to turn natural-language
--           questions into SQL over the NIFTY50 reporting tables.
-- Design rules
--   * Every logical table declares its true grain as PRIMARY KEY.
--   * Relationships only go many-to-one (fact -> dimension) so joins can
--     never fan out and double count.
--   * Portfolio values/wealth indexes are point-in-time: exposed through
--     MAX_BY(value, date) ("latest") metrics, never SUM across dates/strategies.
--   * *_PCT columns are already percentages; returns/weights are fractions.
-- Idempotent: CREATE OR REPLACE ... COPY GRANTS (a semantic view holds no data).
-- Run as  : ACCOUNTADMIN or NIFTY50_AI_ADMIN.
-- =============================================================================
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE NIFTY50_WH;
USE SCHEMA NIFTY50_DB.AI;

CREATE OR REPLACE SEMANTIC VIEW NIFTY50_SEMANTIC_VIEW
  TABLES (
    sectors AS NIFTY50_DB.CLEAN.DIM_SECTOR PRIMARY KEY (SECTOR_CODE)
      WITH SYNONYMS = ('industry group', 'sector') COMMENT = 'Sector dimension, one row per sector',
    eras AS NIFTY50_DB.CLEAN.DIM_MARKET_ERA PRIMARY KEY (ERA_ID)
      WITH SYNONYMS = ('market era', 'market period', 'market regime') COMMENT = 'Named market eras with date ranges',
    companies AS NIFTY50_DB.CLEAN.V_DIM_COMPANY_CURRENT PRIMARY KEY (SYMBOL)
      WITH SYNONYMS = ('company', 'stock', 'constituent') COMMENT = 'Current version of each company (SCD2 current rows)',
    stock_daily AS NIFTY50_DB.CLEAN.VW_STOCK_NORMALIZED PRIMARY KEY (TRADE_DATE, SYMBOL)
      WITH SYNONYMS = ('daily prices', 'stock prices', 'price history', 'trading volume')
      COMMENT = 'One row per trade date and current symbol (old symbols mapped via SYMBOL_ALIAS) with prices, volume and daily return',
    company_perf AS NIFTY50_DB.ANALYTICS.COMPANY_PERFORMANCE PRIMARY KEY (SYMBOL)
      WITH SYNONYMS = ('company returns', 'stock performance', 'company scorecard')
      COMMENT = 'Full-history performance metrics per company',
    sector_daily AS NIFTY50_DB.ANALYTICS.SECTOR_DAILY_PERFORMANCE PRIMARY KEY (TRADE_DATE, SECTOR_CODE)
      COMMENT = 'One row per trade date and sector: equal-weight return, turnover, wealth index, drawdown',
    sector_annual AS NIFTY50_DB.ANALYTICS.SECTOR_ANNUAL_PERFORMANCE PRIMARY KEY (TRADE_YEAR, SECTOR_CODE)
      WITH SYNONYMS = ('annual sector returns', 'yearly performance') COMMENT = 'One row per calendar year and sector',
    sector_era AS NIFTY50_DB.ANALYTICS.SECTOR_ERA_PERFORMANCE PRIMARY KEY (ERA_ID, SECTOR_CODE)
      COMMENT = 'One row per market era and sector',
    sector_scorecard AS NIFTY50_DB.ANALYTICS.SECTOR_SCORECARD PRIMARY KEY (SECTOR_CODE)
      WITH SYNONYMS = ('sector summary', 'sector risk return') COMMENT = 'Full-history metrics per sector',
    strategies AS NIFTY50_DB.STRATEGY.DIM_SECTOR_STRATEGY PRIMARY KEY (STRATEGY_ID)
      WITH SYNONYMS = ('portfolio strategy', 'strategy') COMMENT = 'Strategy configuration (frequency, drift threshold, cost)',
    target_allocation AS NIFTY50_DB.STRATEGY.SECTOR_TARGET_ALLOCATION PRIMARY KEY (STRATEGY_ID, SECTOR_CODE, EFFECTIVE_FROM)
      COMMENT = 'Target sector weights per strategy',
    strategy_scorecard AS NIFTY50_DB.STRATEGY.STRATEGY_SCORECARD PRIMARY KEY (STRATEGY_ID)
      COMMENT = 'Full-history strategy results versus buy-and-hold',
    portfolio_daily AS NIFTY50_DB.STRATEGY.FACT_PORTFOLIO_DAILY PRIMARY KEY (STRATEGY_ID, TRADE_DATE)
      WITH SYNONYMS = ('portfolio value', 'portfolio history') COMMENT = 'One row per strategy and trade date',
    holdings AS NIFTY50_DB.STRATEGY.FACT_PORTFOLIO_HOLDING_DAILY PRIMARY KEY (STRATEGY_ID, TRADE_DATE, SECTOR_CODE)
      WITH SYNONYMS = ('allocation', 'sector weights', 'portfolio drift') COMMENT = 'One row per strategy, trade date and sector',
    rebalance_events AS NIFTY50_DB.STRATEGY.FACT_REBALANCE_EVENT PRIMARY KEY (STRATEGY_ID, REVIEW_DATE, SECTOR_CODE)
      WITH SYNONYMS = ('rebalances', 'rebalancing', 'reviews', 'trades') COMMENT = 'One row per strategy, review date and sector',
    pipeline_runs AS NIFTY50_DB.UTIL.PIPELINE_RUN PRIMARY KEY (RUN_ID)
      WITH SYNONYMS = ('pipeline execution', 'runs') COMMENT = 'One row per orchestrator run',
    step_audit AS NIFTY50_DB.UTIL.STEP_AUDIT PRIMARY KEY (RUN_ID, STEP_NAME, ATTEMPT)
      COMMENT = 'One row per pipeline step attempt',
    batches AS NIFTY50_DB.UTIL.BATCH_AUDIT PRIMARY KEY (BATCH_ID)
      WITH SYNONYMS = ('batch', 'batch audit', 'cdc counts') COMMENT = 'One row per batch with CDC row counts',
    watermarks AS NIFTY50_DB.UTIL.LOAD_WATERMARK PRIMARY KEY (PIPELINE_NAME)
      WITH SYNONYMS = ('watermark', 'high water mark') COMMENT = 'Latest successfully loaded business date per pipeline',
    files AS NIFTY50_DB.UTIL.FILE_MANIFEST PRIMARY KEY (FILE_ID)
      WITH SYNONYMS = ('file manifest', 'source files') COMMENT = 'One row per registered source file'
  )
  RELATIONSHIPS (
    company_sector      AS companies (SECTOR_CODE)        REFERENCES sectors,
    stock_company       AS stock_daily (SYMBOL)           REFERENCES companies,
    perf_sector         AS company_perf (CURRENT_SECTOR_CODE) REFERENCES sectors,
    sdaily_sector       AS sector_daily (SECTOR_CODE)     REFERENCES sectors,
    sannual_sector      AS sector_annual (SECTOR_CODE)    REFERENCES sectors,
    sera_sector         AS sector_era (SECTOR_CODE)       REFERENCES sectors,
    sera_era            AS sector_era (ERA_ID)            REFERENCES eras,
    sscore_sector       AS sector_scorecard (SECTOR_CODE) REFERENCES sectors,
    target_strategy     AS target_allocation (STRATEGY_ID) REFERENCES strategies,
    target_sector       AS target_allocation (SECTOR_CODE) REFERENCES sectors,
    score_strategy      AS strategy_scorecard (STRATEGY_ID) REFERENCES strategies,
    pdaily_strategy     AS portfolio_daily (STRATEGY_ID)  REFERENCES strategies,
    holding_strategy    AS holdings (STRATEGY_ID)         REFERENCES strategies,
    holding_sector      AS holdings (SECTOR_CODE)         REFERENCES sectors,
    rebal_strategy      AS rebalance_events (STRATEGY_ID) REFERENCES strategies,
    rebal_sector        AS rebalance_events (SECTOR_CODE) REFERENCES sectors,
    step_run            AS step_audit (RUN_ID)            REFERENCES pipeline_runs
  )
  FACTS (
    stock_daily.close_price AS CLOSE_PRICE COMMENT = 'Reported closing price (INR), not split adjusted',
    stock_daily.open_price AS OPEN_PRICE,
    stock_daily.high_price AS HIGH_PRICE,
    stock_daily.low_price AS LOW_PRICE,
    stock_daily.vwap AS VWAP COMMENT = 'Volume weighted average price',
    stock_daily.volume AS VOLUME WITH SYNONYMS = ('shares traded', 'trading volume'),
    stock_daily.turnover_inr AS TURNOVER_INR WITH SYNONYMS = ('traded value'),
    stock_daily.deliverable_pct AS DELIVERABLE_PCT COMMENT = 'Deliverable volume share, fraction 0-1 as stored',
    stock_daily.daily_return AS DAILY_RETURN COMMENT = 'Daily return as a fraction (0.01 = 1%)',
    sector_daily.sector_daily_return AS SECTOR_DAILY_RETURN COMMENT = 'Equal-weight sector daily return, fraction',
    sector_daily.market_ew_return AS MARKET_EW_RETURN COMMENT = 'Equal-weight NIFTY 50 basket daily return, fraction (not the official index)',
    sector_daily.excess_return AS EXCESS_RETURN COMMENT = 'Sector minus market daily return, fraction',
    sector_daily.sector_turnover_inr AS SECTOR_TURNOVER_INR,
    sector_daily.turnover_share AS TURNOVER_SHARE COMMENT = 'Sector share of market turnover, fraction',
    sector_daily.cumulative_wealth_index AS CUMULATIVE_WEALTH_INDEX COMMENT = 'Growth of 100 invested; point in time',
    sector_daily.benchmark_wealth_index AS BENCHMARK_WEALTH_INDEX COMMENT = 'Equal-weight benchmark growth of 100; point in time',
    sector_daily.drawdown AS DRAWDOWN COMMENT = 'Drawdown from running peak, fraction (negative)',
    portfolio_daily.portfolio_value AS PORTFOLIO_VALUE COMMENT = 'Rebalanced portfolio value; point in time, never sum across dates',
    portfolio_daily.buy_hold_value AS BUY_HOLD_VALUE COMMENT = 'Buy-and-hold portfolio value; point in time',
    portfolio_daily.daily_return AS DAILY_RETURN COMMENT = 'Rebalanced portfolio daily return, fraction',
    portfolio_daily.buy_hold_return AS BUY_HOLD_RETURN COMMENT = 'Buy-and-hold daily return, fraction',
    portfolio_daily.transaction_cost AS TRANSACTION_COST COMMENT = 'Cost charged on that date (INR)',
    holdings.sleeve_value AS SLEEVE_VALUE COMMENT = 'Value held in the sector; point in time',
    holdings.actual_weight AS ACTUAL_WEIGHT COMMENT = 'Actual sector weight, fraction',
    holdings.target_weight AS TARGET_WEIGHT COMMENT = 'Target sector weight, fraction',
    holdings.drift AS DRIFT COMMENT = 'Actual minus target weight, fraction (positive = overweight)',
    rebalance_events.weight_before AS WEIGHT_BEFORE COMMENT = 'Sector weight before the review, fraction',
    rebalance_events.weight_difference AS WEIGHT_DIFFERENCE COMMENT = 'Target minus weight before, fraction',
    rebalance_events.max_abs_drift AS MAX_ABS_DRIFT COMMENT = 'Largest absolute sector drift on the review date, fraction',
    rebalance_events.trade_value AS TRADE_VALUE COMMENT = 'Positive buy, negative sell (INR)',
    rebalance_events.transaction_cost AS TRANSACTION_COST COMMENT = 'Cost of the sector trade (INR)',
    company_perf.cumulative_return_pct AS CUMULATIVE_RETURN_PCT COMMENT = 'Percent',
    company_perf.cagr_pct AS CAGR_PCT COMMENT = 'Percent',
    company_perf.annualized_volatility_pct AS ANNUALIZED_VOLATILITY_PCT COMMENT = 'Percent',
    company_perf.sharpe_ratio AS SHARPE_RATIO,
    company_perf.max_drawdown_pct AS MAX_DRAWDOWN_PCT COMMENT = 'Percent (negative)',
    company_perf.overall_return_rank AS OVERALL_RETURN_RANK,
    sector_annual.annual_return_pct AS ANNUAL_RETURN_PCT,
    sector_annual.benchmark_return_pct AS BENCHMARK_RETURN_PCT,
    sector_annual.excess_return_pct AS EXCESS_RETURN_PCT,
    sector_annual.annual_volatility_pct AS ANNUAL_VOLATILITY_PCT,
    sector_annual.worst_drawdown_pct AS WORST_DRAWDOWN_PCT,
    sector_era.cagr_pct AS CAGR_PCT,
    sector_era.cumulative_return_pct AS CUMULATIVE_RETURN_PCT,
    sector_era.annual_volatility_pct AS ANNUAL_VOLATILITY_PCT,
    sector_scorecard.cagr_pct AS CAGR_PCT,
    sector_scorecard.annualized_volatility_pct AS ANNUALIZED_VOLATILITY_PCT,
    sector_scorecard.sharpe_ratio AS SHARPE_RATIO,
    sector_scorecard.max_drawdown_pct AS MAX_DRAWDOWN_PCT,
    sector_scorecard.ending_wealth_from_100 AS ENDING_WEALTH_FROM_100,
    sector_scorecard.best_day_pct AS BEST_DAY_PCT,
    sector_scorecard.worst_day_pct AS WORST_DAY_PCT,
    target_allocation.target_weight AS TARGET_WEIGHT COMMENT = 'Fraction',
    strategy_scorecard.ending_value AS ENDING_VALUE,
    strategy_scorecard.buy_hold_ending_value AS BUY_HOLD_ENDING_VALUE,
    strategy_scorecard.cagr_pct AS CAGR_PCT,
    strategy_scorecard.buy_hold_cagr_pct AS BUY_HOLD_CAGR_PCT,
    strategy_scorecard.volatility_pct AS VOLATILITY_PCT,
    strategy_scorecard.sharpe_ratio AS SHARPE_RATIO,
    strategy_scorecard.max_drawdown_pct AS MAX_DRAWDOWN_PCT,
    strategy_scorecard.rebalances_executed AS REBALANCES_EXECUTED,
    strategy_scorecard.reviews_held AS REVIEWS_HELD,
    strategy_scorecard.total_transaction_cost AS TOTAL_TRANSACTION_COST,
    batches.rows_loaded AS ROWS_LOADED,
    batches.rows_inserted AS ROWS_INSERTED,
    batches.rows_updated AS ROWS_UPDATED,
    batches.rows_unchanged AS ROWS_UNCHANGED,
    batches.rows_deleted AS ROWS_DELETED,
    batches.rows_rejected AS ROWS_REJECTED,
    batches.rows_processed AS ROWS_PROCESSED,
    step_audit.duration_seconds AS DATEDIFF('second', START_TIME, END_TIME) COMMENT = 'Step duration in seconds',
    files.rows_loaded AS ROWS_LOADED,
    files.file_size_bytes AS FILE_SIZE_BYTES
  )
  DIMENSIONS (
    sectors.sector_code AS SECTOR_CODE WITH SYNONYMS = ('sector id'),
    sectors.sector_name AS SECTOR_NAME WITH SYNONYMS = ('sector'),
    sectors.sector_description AS SECTOR_DESCRIPTION,
    eras.era_id AS ERA_ID,
    eras.era_name AS ERA_NAME WITH SYNONYMS = ('era', 'period'),
    eras.era_start_date AS START_DATE,
    eras.era_end_date AS END_DATE,
    companies.symbol AS SYMBOL WITH SYNONYMS = ('ticker', 'stock symbol'),
    companies.company_name AS COMPANY_NAME WITH SYNONYMS = ('company', 'stock name'),
    companies.nse_industry AS NSE_INDUSTRY WITH SYNONYMS = ('industry'),
    companies.isin AS ISIN,
    companies.is_index_member AS IS_INDEX_MEMBER COMMENT = 'Current NIFTY 50 member in reference data',
    stock_daily.trade_date AS TRADE_DATE WITH SYNONYMS = ('date', 'day'),
    stock_daily.trade_year AS YEAR(TRADE_DATE) WITH SYNONYMS = ('year', 'calendar year'),
    stock_daily.trade_month AS DATE_TRUNC('MONTH', TRADE_DATE) WITH SYNONYMS = ('month'),
    stock_daily.stock_symbol AS SYMBOL,
    stock_daily.original_symbol AS ORIGINAL_SYMBOL COMMENT = 'Symbol as traded at the time (before alias mapping)',
    stock_daily.is_deleted AS IS_DELETED COMMENT = 'Soft-deleted rows must be excluded',
    stock_daily.return_quality AS RETURN_QUALITY,
    company_perf.symbol AS SYMBOL,
    company_perf.current_sector_code AS CURRENT_SECTOR_CODE,
    company_perf.company_name AS COMPANY_NAME,
    company_perf.sector_name AS SECTOR_NAME,
    company_perf.start_date AS START_DATE,
    company_perf.end_date AS END_DATE,
    company_perf.is_current_index_member AS IS_CURRENT_INDEX_MEMBER,
    sector_daily.trade_date AS TRADE_DATE,
    sector_daily.trade_year AS TRADE_YEAR,
    sector_daily.sector_name AS SECTOR_NAME,
    sector_annual.trade_year AS TRADE_YEAR WITH SYNONYMS = ('year'),
    sector_annual.sector_name AS SECTOR_NAME,
    sector_annual.sector_code AS SECTOR_CODE,
    sector_era.era_name AS ERA_NAME,
    sector_era.era_id AS ERA_ID,
    sector_era.sector_code AS SECTOR_CODE,
    sector_era.sector_name AS SECTOR_NAME,
    sector_era.first_date AS FIRST_DATE,
    sector_era.last_date AS LAST_DATE,
    sector_scorecard.sector_name AS SECTOR_NAME,
    sector_scorecard.sector_code AS SECTOR_CODE,
    sector_scorecard.start_date AS START_DATE,
    sector_scorecard.end_date AS END_DATE,
    strategies.strategy_id AS STRATEGY_ID WITH SYNONYMS = ('strategy code', 'strategy'),
    strategies.strategy_name AS STRATEGY_NAME,
    strategies.rebalance_frequency AS REBALANCE_FREQUENCY,
    strategies.description AS DESCRIPTION,
    target_allocation.strategy_id AS STRATEGY_ID,
    target_allocation.sector_code AS SECTOR_CODE,
    target_allocation.effective_from AS EFFECTIVE_FROM,
    strategy_scorecard.strategy_id AS STRATEGY_ID,
    strategy_scorecard.strategy_name AS STRATEGY_NAME,
    strategy_scorecard.start_date AS START_DATE,
    strategy_scorecard.end_date AS END_DATE,
    portfolio_daily.strategy_id AS STRATEGY_ID,
    portfolio_daily.trade_date AS TRADE_DATE,
    portfolio_daily.is_review_day AS IS_REVIEW_DAY,
    portfolio_daily.is_rebalance_day AS IS_REBALANCE_DAY,
    holdings.strategy_id AS STRATEGY_ID,
    holdings.trade_date AS TRADE_DATE,
    holdings.sector_code AS SECTOR_CODE,
    rebalance_events.strategy_id AS STRATEGY_ID,
    rebalance_events.review_date AS REVIEW_DATE WITH SYNONYMS = ('rebalance date'),
    rebalance_events.sector_code AS SECTOR_CODE,
    rebalance_events.rebalance_action AS REBALANCE_ACTION COMMENT = 'BUY / INCREASE, SELL / REDUCE or HOLD',
    rebalance_events.is_executed AS IS_EXECUTED COMMENT = 'TRUE when the review triggered a rebalance',
    pipeline_runs.run_id AS RUN_ID,
    pipeline_runs.pipeline_name AS PIPELINE_NAME,
    pipeline_runs.run_status AS RUN_STATUS WITH SYNONYMS = ('pipeline status'),
    pipeline_runs.start_time AS START_TIME,
    pipeline_runs.end_time AS END_TIME,
    pipeline_runs.triggered_by AS TRIGGERED_BY,
    step_audit.step_name AS STEP_NAME,
    step_audit.step_status AS STEP_STATUS,
    step_audit.attempt AS ATTEMPT,
    step_audit.step_start_time AS START_TIME,
    batches.batch_id AS BATCH_ID,
    batches.batch_type AS BATCH_TYPE,
    batches.batch_status AS BATCH_STATUS,
    batches.batch_start_time AS START_TIME,
    batches.run_id AS RUN_ID,
    watermarks.pipeline_name AS PIPELINE_NAME,
    watermarks.watermark_date AS WATERMARK_DATE WITH SYNONYMS = ('watermark', 'latest loaded date'),
    watermarks.last_successful_batch_id AS LAST_SUCCESSFUL_BATCH_ID,
    watermarks.updated_at AS UPDATED_AT,
    files.file_id AS FILE_ID,
    files.file_name AS FILE_NAME,
    files.file_status AS FILE_STATUS,
    files.file_type AS FILE_TYPE,
    files.source_system AS SOURCE_SYSTEM,
    files.min_business_date AS MIN_BUSINESS_DATE,
    files.max_business_date AS MAX_BUSINESS_DATE,
    files.loaded_at AS LOADED_AT,
    files.batch_id AS BATCH_ID
  )
  METRICS (
    stock_daily.avg_close_price AS AVG(CLOSE_PRICE),
    stock_daily.latest_close_price AS MAX_BY(CLOSE_PRICE, TRADE_DATE) COMMENT = 'Close on the latest date in the filter',
    stock_daily.total_volume AS SUM(VOLUME),
    stock_daily.avg_daily_volume AS AVG(VOLUME),
    stock_daily.total_turnover_inr AS SUM(TURNOVER_INR),
    stock_daily.trading_days AS COUNT(DISTINCT TRADE_DATE),
    stock_daily.compounded_return_pct AS (EXP(SUM(LN(GREATEST(1 + DAILY_RETURN, 0.000001)))) - 1) * 100
      COMMENT = 'Compounded return over the selected dates, percent',
    stock_daily.annualized_volatility_pct AS STDDEV(DAILY_RETURN) * SQRT(252) * 100 COMMENT = 'Percent',
    company_perf.company_avg_company_cagr_pct AS AVG(company_perf.cagr_pct) COMMENT = 'Percent',
    company_perf.company_cumulative_return_pct AS MAX(company_perf.cumulative_return_pct) COMMENT = 'Percent; one row per company',
    company_perf.company_cagr_pct AS MAX(company_perf.cagr_pct) COMMENT = 'Percent; one row per company',
    company_perf.company_volatility_pct AS MAX(company_perf.annualized_volatility_pct) COMMENT = 'Percent; one row per company',
    company_perf.company_sharpe_ratio AS MAX(company_perf.sharpe_ratio),
    company_perf.company_max_drawdown_pct AS MIN(company_perf.max_drawdown_pct) COMMENT = 'Percent (negative)',
    company_perf.company_overall_return_rank AS MIN(company_perf.overall_return_rank) COMMENT = '1 = highest cumulative return',
    sector_daily.compounded_sector_return_pct AS (EXP(SUM(LN(1 + SECTOR_DAILY_RETURN))) - 1) * 100 COMMENT = 'Percent over selected dates (per sector)',
    sector_daily.compounded_market_return_pct AS (EXP(SUM(LN(1 + MARKET_EW_RETURN))) - 1) * 100 COMMENT = 'Equal-weight benchmark, percent; group by sector to avoid double counting dates',
    sector_daily.sector_volatility_pct AS STDDEV(SECTOR_DAILY_RETURN) * SQRT(252) * 100,
    sector_daily.avg_turnover_share_pct AS AVG(TURNOVER_SHARE) * 100,
    sector_daily.latest_wealth_index AS MAX_BY(CUMULATIVE_WEALTH_INDEX, TRADE_DATE),
    sector_daily.worst_drawdown_pct AS MIN(DRAWDOWN) * 100,
    sector_annual.yearly_annual_return_pct AS AVG(sector_annual.annual_return_pct) COMMENT = 'Percent; one row per year and sector, so AVG equals the value at that grain',
    sector_annual.yearly_benchmark_return_pct AS AVG(sector_annual.benchmark_return_pct) COMMENT = 'Percent',
    sector_annual.yearly_excess_return_pct AS AVG(sector_annual.excess_return_pct) COMMENT = 'Percent',
    sector_annual.yearly_annual_volatility_pct AS AVG(sector_annual.annual_volatility_pct) COMMENT = 'Percent',
    sector_annual.yearly_worst_drawdown_pct AS MIN(sector_annual.worst_drawdown_pct) COMMENT = 'Percent',
    sector_era.era_cagr_pct AS AVG(sector_era.cagr_pct) COMMENT = 'Percent; one row per era and sector',
    sector_era.era_cumulative_return_pct AS AVG(sector_era.cumulative_return_pct) COMMENT = 'Percent',
    sector_era.era_volatility_pct AS AVG(sector_era.annual_volatility_pct) COMMENT = 'Percent',
    sector_scorecard.sector_cagr_pct AS MAX(sector_scorecard.cagr_pct) WITH SYNONYMS = ('compound annual growth rate') COMMENT = 'Percent; one row per sector',
    sector_scorecard.sector_volatility_pct AS MAX(sector_scorecard.annualized_volatility_pct) WITH SYNONYMS = ('risk') COMMENT = 'Percent',
    sector_scorecard.sector_sharpe_ratio AS MAX(sector_scorecard.sharpe_ratio),
    sector_scorecard.sector_max_drawdown_pct AS MIN(sector_scorecard.max_drawdown_pct) COMMENT = 'Percent (negative)',
    sector_scorecard.sector_ending_wealth_from_100 AS MAX(sector_scorecard.ending_wealth_from_100),
    sector_scorecard.sector_best_day_pct AS MAX(sector_scorecard.best_day_pct),
    sector_scorecard.sector_worst_day_pct AS MIN(sector_scorecard.worst_day_pct),
    target_allocation.target_weight_pct AS SUM(target_allocation.target_weight) * 100 COMMENT = 'Percent; sums to 100 per strategy',
    strategy_scorecard.strategy_ending_value AS MAX(strategy_scorecard.ending_value),
    strategy_scorecard.strategy_buy_hold_ending_value AS MAX(strategy_scorecard.buy_hold_ending_value),
    strategy_scorecard.strategy_cagr_pct AS MAX(strategy_scorecard.cagr_pct) COMMENT = 'Percent',
    strategy_scorecard.strategy_buy_hold_cagr_pct AS MAX(strategy_scorecard.buy_hold_cagr_pct) COMMENT = 'Percent',
    strategy_scorecard.strategy_volatility_pct AS MAX(strategy_scorecard.volatility_pct),
    strategy_scorecard.strategy_sharpe_ratio AS MAX(strategy_scorecard.sharpe_ratio),
    strategy_scorecard.strategy_max_drawdown_pct AS MIN(strategy_scorecard.max_drawdown_pct),
    strategy_scorecard.strategy_rebalances_executed AS SUM(strategy_scorecard.rebalances_executed) WITH SYNONYMS = ('number of rebalances'),
    strategy_scorecard.strategy_reviews_held AS SUM(strategy_scorecard.reviews_held),
    strategy_scorecard.strategy_total_transaction_cost AS SUM(strategy_scorecard.total_transaction_cost) WITH SYNONYMS = ('total cost', 'trading cost'),
    portfolio_daily.latest_portfolio_value AS MAX_BY(PORTFOLIO_VALUE, TRADE_DATE) COMMENT = 'Value on the latest date; group by strategy',
    portfolio_daily.latest_buy_hold_value AS MAX_BY(BUY_HOLD_VALUE, TRADE_DATE),
    portfolio_daily.sum_transaction_cost AS SUM(portfolio_daily.transaction_cost),
    portfolio_daily.rebalance_days AS COUNT_IF(IS_REBALANCE_DAY),
    holdings.avg_actual_weight_pct AS AVG(ACTUAL_WEIGHT) * 100,
    holdings.avg_target_weight_pct AS AVG(holdings.target_weight) * 100,
    holdings.max_abs_drift_pct AS MAX(ABS(DRIFT)) * 100,
    rebalance_events.executed_rebalances AS COUNT(DISTINCT IFF(IS_EXECUTED, STRATEGY_ID || '|' || REVIEW_DATE, NULL))
      WITH SYNONYMS = ('rebalance count') COMMENT = 'Distinct executed review dates (events are stored per sector)',
    rebalance_events.reviews AS COUNT(DISTINCT STRATEGY_ID || '|' || REVIEW_DATE),
    rebalance_events.event_transaction_cost AS SUM(rebalance_events.transaction_cost),
    rebalance_events.total_abs_trade_value AS SUM(ABS(TRADE_VALUE)),
    pipeline_runs.run_count AS COUNT(RUN_ID),
    pipeline_runs.successful_runs AS COUNT_IF(RUN_STATUS = 'SUCCESS'),
    pipeline_runs.failed_runs AS COUNT_IF(RUN_STATUS = 'FAILED'),
    step_audit.avg_step_duration_seconds AS AVG(step_audit.duration_seconds),
    batches.batch_count AS COUNT(BATCH_ID),
    batches.total_rows_inserted AS SUM(ROWS_INSERTED),
    batches.total_rows_updated AS SUM(ROWS_UPDATED),
    batches.total_rows_unchanged AS SUM(ROWS_UNCHANGED),
    batches.total_rows_rejected AS SUM(ROWS_REJECTED),
    files.file_count AS COUNT(files.file_id),
    files.total_rows_loaded AS SUM(files.rows_loaded)
  )
  COMMENT = 'NIFTY 50 historical market, sector, strategy and pipeline semantic model for Cortex Analyst'
  AI_SQL_GENERATION 'Data covers NIFTY 50 stocks from 2000-01-03 to the latest loaded trade date (2021-04-30 at build time); eras after that have no data. Columns ending in _PCT are already percentages: never multiply them by 100. DAILY_RETURN, SECTOR_DAILY_RETURN, weights, drift and drawdown columns are fractions: multiply by 100 to show percent. Never SUM portfolio values, sleeve values or wealth indexes across dates or strategies; use the value on a specific date or the latest date per strategy. Count rebalances as distinct executed review dates per strategy, or use STRATEGY_SCORECARD.REBALANCES_EXECUTED. Always exclude IS_DELETED = TRUE rows from stock daily data. Filter companies by SYMBOL or COMPANY_NAME through the companies table; stock_daily already maps historical symbols to current symbols. For full-history sector or company rankings use the scorecard tables (SECTOR_SCORECARD, COMPANY_PERFORMANCE) rather than recomputing from daily data. Exclude sector code UNMAPPED from sector rankings unless asked. Always include the date range columns in results and order rankings explicitly. Limit results to at most 1000 rows. The benchmark is an equal-weight basket, not the official NIFTY 50 index.'
  AI_VERIFIED_QUERIES (
    highest_cagr_sector AS (
      QUESTION 'Which sector had the highest CAGR in the available historical data?'
      ONBOARDING_QUESTION TRUE
      SQL 'SELECT sector_name, cagr_pct, annualized_volatility_pct, sharpe_ratio, start_date, end_date FROM __sector_scorecard WHERE sector_code <> ''UNMAPPED'' ORDER BY cagr_pct DESC NULLS LAST LIMIT 1'
    ),
    lowest_vol_sector AS (
      QUESTION 'Which sector had the lowest historical volatility?'
      SQL 'SELECT sector_name, annualized_volatility_pct, cagr_pct, start_date, end_date FROM __sector_scorecard WHERE sector_code <> ''UNMAPPED'' ORDER BY annualized_volatility_pct ASC NULLS LAST LIMIT 1'
    ),
    top5_companies AS (
      QUESTION 'Show the top five companies by historical return'
      ONBOARDING_QUESTION TRUE
      SQL 'SELECT overall_return_rank, symbol, company_name, sector_name, cumulative_return_pct, cagr_pct, start_date, end_date FROM __company_perf ORDER BY cumulative_return_pct DESC NULLS LAST LIMIT 5'
    ),
    it_vs_hc_annual AS (
      QUESTION 'Compare IT and Healthcare annual performance'
      ONBOARDING_QUESTION TRUE
      SQL 'SELECT trade_year, sector_name, annual_return_pct, annual_volatility_pct, benchmark_return_pct FROM __sector_annual WHERE sector_code IN (''IT'', ''HEALTHCARE'') ORDER BY trade_year, sector_name'
    ),
    compare_strategies AS (
      QUESTION 'Compare CORE4_EQUAL and IT_HC_5050 strategies'
      ONBOARDING_QUESTION TRUE
      SQL 'SELECT strategy_id, start_date, end_date, ending_value, buy_hold_ending_value, cagr_pct, buy_hold_cagr_pct, volatility_pct, sharpe_ratio, max_drawdown_pct, rebalances_executed, total_transaction_cost FROM __strategy_scorecard ORDER BY strategy_id'
    ),
    rebalance_count AS (
      QUESTION 'How many portfolio rebalances were executed?'
      SQL 'SELECT strategy_id, COUNT(DISTINCT review_date) AS executed_rebalances, MIN(review_date) AS first_rebalance, MAX(review_date) AS last_rebalance FROM __rebalance_events WHERE is_executed GROUP BY strategy_id ORDER BY strategy_id'
    ),
    transaction_cost AS (
      QUESTION 'What was the total transaction cost for each strategy?'
      SQL 'SELECT strategy_id, total_transaction_cost, rebalances_executed, start_date, end_date FROM __strategy_scorecard ORDER BY strategy_id'
    ),
    latest_pipeline AS (
      QUESTION 'Show the latest pipeline execution status'
      SQL 'SELECT run_id, pipeline_name, run_status, start_time, end_time, triggered_by FROM __pipeline_runs ORDER BY start_time DESC LIMIT 1'
    ),
    latest_batch_counts AS (
      QUESTION 'How many records were inserted and updated in the latest relevant batch?'
      SQL 'SELECT batch_id, batch_type, batch_status, batch_start_time, rows_loaded, rows_inserted, rows_updated, rows_unchanged, rows_rejected FROM __batches WHERE COALESCE(rows_loaded, 0) + COALESCE(rows_processed, 0) > 0 ORDER BY batch_start_time DESC LIMIT 1'
    ),
    latest_watermark AS (
      QUESTION 'What is the latest watermark date?'
      SQL 'SELECT pipeline_name, watermark_date, last_successful_batch_id, updated_at FROM __watermarks ORDER BY pipeline_name'
    )
  )
  COPY GRANTS;

GRANT SELECT ON SEMANTIC VIEW NIFTY50_SEMANTIC_VIEW TO ROLE NIFTY50_AI_APP;

-- Validation
SHOW SEMANTIC VIEWS IN SCHEMA NIFTY50_DB.AI;
SHOW SEMANTIC METRICS IN NIFTY50_SEMANTIC_VIEW;

-- Query the semantic view directly (SEMANTIC_VIEW table function)
SELECT * FROM SEMANTIC_VIEW(
    NIFTY50_SEMANTIC_VIEW
    DIMENSIONS sectors.sector_name
    METRICS sector_scorecard.sector_cagr_pct, sector_scorecard.sector_volatility_pct
) ORDER BY sector_cagr_pct DESC NULLS LAST;

SELECT * FROM SEMANTIC_VIEW(
    NIFTY50_SEMANTIC_VIEW
    DIMENSIONS strategies.strategy_id
    METRICS rebalance_events.executed_rebalances, strategy_scorecard.strategy_rebalances_executed, strategy_scorecard.strategy_total_transaction_cost
);
