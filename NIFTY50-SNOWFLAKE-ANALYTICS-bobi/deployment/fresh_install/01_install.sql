-- sql/setup/01_create_warehouse.sql
-- =============================================
-- Project : NIFTY50 Stock Market Analytics
-- File    : 01_create_warehouse.sql
-- Purpose : Create dedicated compute warehouse
-- =============================================

USE ROLE SYSADMIN;

CREATE WAREHOUSE IF NOT EXISTS NIFTY50_WH
    WAREHOUSE_TYPE = 'STANDARD'
    WAREHOUSE_SIZE = 'XSMALL'
    AUTO_SUSPEND = 60
    AUTO_RESUME = TRUE
    INITIALLY_SUSPENDED = TRUE
    COMMENT = 'Dedicated warehouse for NIFTY50 analytics';

SHOW WAREHOUSES LIKE 'NIFTY50_WH';

-- sql/setup/02_create_database_schemas.sql
-- =============================================
-- Project : NIFTY50 Stock Market Analytics
-- Purpose : Database and schema initialization
-- =============================================

USE ROLE SYSADMIN;

CREATE DATABASE IF NOT EXISTS NIFTY50_DB
    COMMENT = 'NIFTY50 Stock Market Analytics using Medallion Architecture';

USE DATABASE NIFTY50_DB;

-- ===========================================
--Schemas 
-- ===========================================

-- Bronze Layer
CREATE SCHEMA IF NOT EXISTS NIFTY50_DB.BRONZE
    COMMENT = 'Original source data without business transformations';

-- Silver Layer
CREATE SCHEMA IF NOT EXISTS NIFTY50_DB.SILVER
    COMMENT = 'Cleaned, normalized and validated data';

-- Gold Layer
CREATE SCHEMA IF NOT EXISTS NIFTY50_DB.GOLD
    COMMENT = 'CDC, SCD, dimensional modeling and business analytics';

-- Auditing
CREATE SCHEMA IF NOT EXISTS NIFTY50_DB.AUDIT
    COMMENT = 'Independent pipeline auditing and data change tracking';

-- Utilities
CREATE SCHEMA IF NOT EXISTS NIFTY50_DB.UTIL
    COMMENT = 'File formats, stages and pipeline configuration';

SHOW DATABASES LIKE 'NIFTY50_DB';

SHOW SCHEMAS IN DATABASE NIFTY50_DB;

-- sql/setup/03_create_roles.sql
-- Run once in the training account after warehouse and schema setup.
-- This first stage grants access to the containers only.
USE ROLE USERADMIN;
CREATE ROLE IF NOT EXISTS NIFTY50_DEVELOPER
    COMMENT = 'Development role for NIFTY50 data pipelines';

USE ROLE SECURITYADMIN;
-- SYSADMIN inherits the developer role, never the reverse.
GRANT ROLE NIFTY50_DEVELOPER TO ROLE SYSADMIN;

USE ROLE SYSADMIN;
GRANT USAGE ON WAREHOUSE NIFTY50_WH TO ROLE NIFTY50_DEVELOPER;
GRANT USAGE ON DATABASE NIFTY50_DB TO ROLE NIFTY50_DEVELOPER;
GRANT USAGE ON SCHEMA NIFTY50_DB.BRONZE TO ROLE NIFTY50_DEVELOPER;
GRANT USAGE ON SCHEMA NIFTY50_DB.SILVER TO ROLE NIFTY50_DEVELOPER;
GRANT USAGE ON SCHEMA NIFTY50_DB.GOLD TO ROLE NIFTY50_DEVELOPER;
GRANT USAGE ON SCHEMA NIFTY50_DB.AUDIT TO ROLE NIFTY50_DEVELOPER;
GRANT USAGE ON SCHEMA NIFTY50_DB.UTIL TO ROLE NIFTY50_DEVELOPER;

-- sql/setup/04_grant_developer_privileges.sql
-- =============================================
-- Project : NIFTY50 Stock Market Analytics
-- Purpose : Layer-specific developer privileges
-- =============================================

USE ROLE SYSADMIN;

USE DATABASE NIFTY50_DB;

-- =============================================
-- SILVER LAYER
-- =============================================

GRANT CREATE TABLE, CREATE VIEW
ON SCHEMA NIFTY50_DB.SILVER
TO ROLE NIFTY50_DEVELOPER;

-- =============================================
-- GOLD LAYER
-- =============================================

GRANT CREATE TABLE, CREATE VIEW
ON SCHEMA NIFTY50_DB.GOLD
TO ROLE NIFTY50_DEVELOPER;

USE ROLE SECURITYADMIN;

SHOW GRANTS TO ROLE NIFTY50_DEVELOPER;

-- sql/setup/05_analyst_auditor_roles.sql
-- =============================================
-- Project : NIFTY50 Stock Market Analytics
-- Purpose : Analyst and Auditor role creation
-- =============================================

USE ROLE USERADMIN;

-- Create Analyst Role
CREATE ROLE IF NOT EXISTS NIFTY50_ANALYST
    COMMENT = 'Read access to business-ready Gold datasets';

-- Create Auditor Role
CREATE ROLE IF NOT EXISTS NIFTY50_AUDITOR
    COMMENT = 'Read access to audit logs and data lineage';

-- Establish role hierarchy
USE ROLE SECURITYADMIN;

GRANT ROLE NIFTY50_ANALYST
TO ROLE SYSADMIN;

GRANT ROLE NIFTY50_AUDITOR
TO ROLE SYSADMIN;

USE ROLE SYSADMIN;

-- Warehouse access
GRANT USAGE ON WAREHOUSE NIFTY50_WH
TO ROLE NIFTY50_ANALYST;

-- Database access
GRANT USAGE ON DATABASE NIFTY50_DB
TO ROLE NIFTY50_ANALYST;

-- Gold schema access
GRANT USAGE ON SCHEMA NIFTY50_DB.GOLD
TO ROLE NIFTY50_ANALYST;

-- Warehouse access
GRANT USAGE ON WAREHOUSE NIFTY50_WH
TO ROLE NIFTY50_AUDITOR;

-- Database access
GRANT USAGE ON DATABASE NIFTY50_DB
TO ROLE NIFTY50_AUDITOR;

-- Audit schema access
GRANT USAGE ON SCHEMA NIFTY50_DB.AUDIT
TO ROLE NIFTY50_AUDITOR;

USE ROLE SECURITYADMIN;

SHOW GRANTS TO ROLE NIFTY50_ANALYST;

SHOW GRANTS TO ROLE NIFTY50_AUDITOR;

-- sql/setup/06_pipeline_roles.sql
USE ROLE USERADMIN;
CREATE ROLE IF NOT EXISTS NIFTY50_PIPELINE_ROLE;
CREATE ROLE IF NOT EXISTS NIFTY50_AI_READER;
USE ROLE SECURITYADMIN;
GRANT ROLE NIFTY50_PIPELINE_ROLE TO ROLE SYSADMIN;
GRANT ROLE NIFTY50_AI_READER TO ROLE SYSADMIN;
USE ROLE SYSADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;
GRANT USAGE ON DATABASE NIFTY50_DB TO ROLE NIFTY50_AI_READER;
GRANT USAGE ON SCHEMA GOLD TO ROLE NIFTY50_AI_READER;
GRANT USAGE ON WAREHOUSE NIFTY50_WH TO ROLE NIFTY50_AI_READER;
GRANT USAGE ON DATABASE NIFTY50_DB TO ROLE NIFTY50_PIPELINE_ROLE;
GRANT USAGE ON WAREHOUSE NIFTY50_WH TO ROLE NIFTY50_PIPELINE_ROLE;
GRANT USAGE ON SCHEMA UTIL TO ROLE NIFTY50_PIPELINE_ROLE;

-- sql/audit/01_create_pipeline_run.sql
-- Reconstructed from the verified 10-column audit table. Existing rows are preserved.
USE ROLE SYSADMIN;
USE DATABASE NIFTY50_DB;
CREATE TABLE IF NOT EXISTS AUDIT.PIPELINE_RUN (
 EVENT_ID VARCHAR(36) DEFAULT UUID_STRING() NOT NULL,
 RUN_ID VARCHAR(36) NOT NULL,
 PIPELINE_NAME VARCHAR(100) NOT NULL,
 BATCH_ID VARCHAR(100) NOT NULL,
 RUN_STATUS VARCHAR(20) NOT NULL,
 EVENT_TIME TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP() NOT NULL,
 EXECUTED_BY VARCHAR(255) DEFAULT CURRENT_USER() NOT NULL,
 EXECUTION_ROLE VARCHAR(255) DEFAULT CURRENT_ROLE() NOT NULL,
 ERROR_MESSAGE VARCHAR(5000), COMMENTS VARCHAR(1000)
);
GRANT SELECT, INSERT ON TABLE AUDIT.PIPELINE_RUN TO ROLE NIFTY50_DEVELOPER;
GRANT SELECT ON TABLE AUDIT.PIPELINE_RUN TO ROLE NIFTY50_AUDITOR;

-- sql/setup/07_storage.sql
USE ROLE SYSADMIN;
USE DATABASE NIFTY50_DB;
CREATE FILE FORMAT IF NOT EXISTS UTIL.N50_CSV TYPE=CSV SKIP_HEADER=1 FIELD_OPTIONALLY_ENCLOSED_BY='"' TRIM_SPACE=FALSE EMPTY_FIELD_AS_NULL=FALSE NULL_IF=('__N50_RESERVED_NULL_7C21__') ESCAPE_UNENCLOSED_FIELD=NONE ERROR_ON_COLUMN_COUNT_MISMATCH=TRUE;
CREATE STAGE IF NOT EXISTS UTIL.N50_INPUT FILE_FORMAT=(FORMAT_NAME='NIFTY50_DB.UTIL.N50_CSV');
CREATE TABLE IF NOT EXISTS BRONZE.PRICES_RAW (
  batch_id VARCHAR, source_file VARCHAR, row_no NUMBER,
  d VARCHAR, sym VARCHAR, series VARCHAR, prev VARCHAR, op VARCHAR, hi VARCHAR, lo VARCHAR, last_px VARCHAR, cl VARCHAR, vwap VARCHAR, vol VARCHAR, turnover VARCHAR, trades VARCHAR, delivery VARCHAR, pct VARCHAR);
CREATE TABLE IF NOT EXISTS BRONZE.COMPANIES_RAW (
  batch_id VARCHAR, source_file VARCHAR, row_no NUMBER,
  company VARCHAR, industry VARCHAR, sym VARCHAR, series VARCHAR, isin VARCHAR);
CREATE TABLE IF NOT EXISTS AUDIT.N50_EVENTS (
  run_id VARCHAR, batch_id VARCHAR, step_name VARCHAR, status VARCHAR, row_count_value NUMBER, message VARCHAR, event_time TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP());
CREATE TABLE IF NOT EXISTS AUDIT.N50_CHANGES (
  run_id VARCHAR, batch_id VARCHAR, layer_name VARCHAR, entity VARCHAR, record_key VARCHAR, action_type VARCHAR, before_value VARIANT, after_value VARIANT, changed_at TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP());
CREATE TABLE IF NOT EXISTS SILVER.COMPANY_BATCH (
  batch_id VARCHAR, row_no NUMBER, company VARCHAR, industry VARCHAR, symbol VARCHAR, series VARCHAR, isin VARCHAR);
CREATE TABLE IF NOT EXISTS SILVER.PRICE_BATCH (
  batch_id VARCHAR, row_no NUMBER, trade_date DATE, symbol VARCHAR, series VARCHAR, prev_close NUMBER(24,6), open_price NUMBER(24,6), high_price NUMBER(24,6), low_price NUMBER(24,6), last_price NUMBER(24,6), close_price NUMBER(24,6), vwap NUMBER(24,6), volume NUMBER, turnover NUMBER(38,6), trades NUMBER, deliverable_volume NUMBER, delivery_ratio NUMBER(18,10));
CREATE TABLE IF NOT EXISTS GOLD.DIM_COMPANY (
  company_sk VARCHAR, isin VARCHAR, symbol VARCHAR, company VARCHAR, industry VARCHAR, series VARCHAR, valid_from TIMESTAMP_NTZ, valid_to TIMESTAMP_NTZ, is_current BOOLEAN, batch_id VARCHAR);
CREATE TABLE IF NOT EXISTS GOLD.FACT_STOCK_DAILY (
  isin VARCHAR, trade_date DATE, series VARCHAR, prev_close NUMBER(24,6), open_price NUMBER(24,6), high_price NUMBER(24,6), low_price NUMBER(24,6), last_price NUMBER(24,6), close_price NUMBER(24,6), vwap NUMBER(24,6), volume NUMBER, turnover NUMBER(38,6), trades NUMBER, deliverable_volume NUMBER, delivery_ratio NUMBER(18,10), batch_id VARCHAR, row_no NUMBER);
CREATE TABLE IF NOT EXISTS GOLD.PORTFOLIO_DAILY (
  run_id VARCHAR, strategy VARCHAR, trade_date DATE, nav FLOAT, hold_nav FLOAT, rebalance BOOLEAN, fee FLOAT, weights VARIANT);
-- Serialize pipeline writes. Control data is separate from stock and audit records.
CREATE TABLE IF NOT EXISTS UTIL.N50_CONTROL AS
 SELECT 1 AS lock_id, 0::NUMBER AS generation, NULL::VARCHAR AS last_batch, NULL::DATE AS high_water_date;
CREATE TABLE IF NOT EXISTS UTIL.BATCH_QUEUE (
 batch_id VARCHAR NOT NULL, requested_at TIMESTAMP_LTZ DEFAULT CURRENT_TIMESTAMP(), state VARCHAR DEFAULT 'READY');
CREATE TABLE IF NOT EXISTS GOLD.DIM_STRATEGY (
 strategy VARCHAR,sector VARCHAR,initial_nav FLOAT,threshold FLOAT,cost_bps FLOAT,review_frequency VARCHAR);
INSERT INTO GOLD.DIM_STRATEGY
SELECT column1,column2,100000,0.05,10,'MONTHLY' FROM VALUES
 ('CORE4_EQUAL','IT'),('CORE4_EQUAL','PHARMA'),('CORE4_EQUAL','FINANCIAL SERVICES'),('CORE4_EQUAL','ENERGY'),
 ('IT_HC_5050','IT'),('IT_HC_5050','PHARMA')
WHERE NOT EXISTS(SELECT 1 FROM GOLD.DIM_STRATEGY);

-- sql/silver/05_quality_views.sql
USE ROLE SYSADMIN;
USE DATABASE NIFTY50_DB;
CREATE OR REPLACE VIEW UTIL.SYMBOL_MAP AS SELECT column1 AS old_symbol,column2 AS canonical FROM VALUES ('BAJAUTOFIN','BAJFINANCE'),
('BHARTI','BHARTIARTL'),
('HEROHONDA','HEROMOTOCO'),
('HINDALC0','HINDALCO'),
('HINDLEVER','HINDUNILVR'),
('INFOSYSTCH','INFY'),
('JSWSTL','JSWSTEEL'),
('KOTAKMAH','KOTAKBANK'),
('MUNDRAPORT','ADANIPORTS'),
('SESAGOA','VEDL'),
('SSLT','VEDL'),
('TELCO','TATAMOTORS'),
('TISCO','TATASTEEL'),
('UNIPHOS','UPL'),
('UTIBANK','AXISBANK'),
('ZEETELE','ZEEL');
CREATE OR REPLACE VIEW SILVER.COMPANY_CHECK AS
WITH c AS (SELECT batch_id,row_no,TRIM(company) company, UPPER(TRIM(industry)) industry,
UPPER(TRIM(sym)) symbol, UPPER(TRIM(series)) series, UPPER(TRIM(isin)) isin FROM BRONZE.COMPANIES_RAW)
SELECT c.*,CASE WHEN COALESCE(company,'')='' OR COALESCE(industry,'')='' OR COALESCE(symbol,'')=''
 OR LENGTH(COALESCE(isin,''))<>12 OR COALESCE(series,'')<>'EQ' THEN 'INVALID_MASTER'
 WHEN COUNT(*) OVER(PARTITION BY batch_id,isin)>1 OR COUNT(*) OVER(PARTITION BY batch_id,symbol)>1 THEN 'DUPLICATE_MASTER' END AS reason FROM c;
CREATE OR REPLACE VIEW SILVER.PRICE_CHECK AS
WITH p AS (SELECT r.batch_id,r.row_no,TRY_TO_DATE(TRIM(r.d),'YYYY-MM-DD') trade_date,
COALESCE(a.canonical,UPPER(TRIM(r.sym))) symbol,UPPER(TRIM(r.series)) series,
TRY_TO_DECIMAL(NULLIF(TRIM(r.prev),''),24,6) AS prev_close,
TRY_TO_DECIMAL(NULLIF(TRIM(r.op),''),24,6) AS open_price,
TRY_TO_DECIMAL(NULLIF(TRIM(r.hi),''),24,6) AS high_price,
TRY_TO_DECIMAL(NULLIF(TRIM(r.lo),''),24,6) AS low_price,
TRY_TO_DECIMAL(NULLIF(TRIM(r.last_px),''),24,6) AS last_price,
TRY_TO_DECIMAL(NULLIF(TRIM(r.cl),''),24,6) AS close_price,
TRY_TO_DECIMAL(NULLIF(TRIM(r.vwap),''),24,6) AS vwap,
TRY_TO_DECIMAL(NULLIF(TRIM(r.vol),''),38,0) AS volume,
TRY_TO_DECIMAL(NULLIF(TRIM(r.turnover),''),38,6) AS turnover,
TRY_TO_DECIMAL(NULLIF(TRIM(r.trades),''),38,0) AS trades,
TRY_TO_DECIMAL(NULLIF(TRIM(r.delivery),''),38,0) AS deliverable_volume,
TRY_TO_DECIMAL(NULLIF(TRIM(r.pct),''),18,10) AS delivery_ratio
FROM BRONZE.PRICES_RAW r LEFT JOIN UTIL.SYMBOL_MAP a ON UPPER(TRIM(r.sym))=a.old_symbol)
SELECT p.*,CASE
 WHEN p.trade_date IS NULL THEN 'INVALID_DATE'
 WHEN m.isin IS NULL THEN 'UNKNOWN_SYMBOL_OR_SERIES'
 WHEN (NULLIF(TRIM(r.prev),'') IS NOT NULL AND p.prev_close IS NULL) OR (NULLIF(TRIM(r.op),'') IS NOT NULL AND p.open_price IS NULL) OR (NULLIF(TRIM(r.hi),'') IS NOT NULL AND p.high_price IS NULL) OR (NULLIF(TRIM(r.lo),'') IS NOT NULL AND p.low_price IS NULL) OR (NULLIF(TRIM(r.last_px),'') IS NOT NULL AND p.last_price IS NULL) OR (NULLIF(TRIM(r.cl),'') IS NOT NULL AND p.close_price IS NULL) OR (NULLIF(TRIM(r.vwap),'') IS NOT NULL AND p.vwap IS NULL) OR (NULLIF(TRIM(r.vol),'') IS NOT NULL AND p.volume IS NULL) OR (NULLIF(TRIM(r.turnover),'') IS NOT NULL AND p.turnover IS NULL) OR (NULLIF(TRIM(r.trades),'') IS NOT NULL AND p.trades IS NULL) OR (NULLIF(TRIM(r.delivery),'') IS NOT NULL AND p.deliverable_volume IS NULL) OR (NULLIF(TRIM(r.pct),'') IS NOT NULL AND p.delivery_ratio IS NULL) THEN 'INVALID_NUMERIC'
 WHEN COALESCE(LEAST(p.open_price,p.close_price,p.low_price,p.high_price),0)<=0
 OR p.high_price<GREATEST(p.open_price,p.close_price) OR p.low_price>LEAST(p.open_price,p.close_price) THEN 'INVALID_OHLC'
 WHEN (NULLIF(TRIM(r.trades),'') IS NOT NULL AND NOT REGEXP_LIKE(TRIM(r.trades),'[0-9]+([.]0+)?'))
 OR (NULLIF(TRIM(r.delivery),'') IS NOT NULL AND NOT REGEXP_LIKE(TRIM(r.delivery),'[0-9]+([.]0+)?')) THEN 'NONINTEGER_COUNT'
 WHEN COALESCE(p.volume,-1)<0 OR p.trades<0 OR p.deliverable_volume<0 OR p.delivery_ratio NOT BETWEEN 0 AND 1
 OR NOT REGEXP_LIKE(TRIM(r.vol),'[0-9]+([.]0+)?') THEN 'INVALID_QUANTITY'
 WHEN COUNT(*) OVER(PARTITION BY p.batch_id,p.symbol,p.trade_date,p.series)>1 THEN 'AMBIGUOUS_DUPLICATE'
 END AS reason
FROM p JOIN BRONZE.PRICES_RAW r ON p.batch_id=r.batch_id AND p.row_no=r.row_no
LEFT JOIN SILVER.COMPANY_BATCH m ON m.batch_id=p.batch_id AND m.symbol=p.symbol AND m.series=p.series;
CREATE OR REPLACE VIEW GOLD.INCOMING_PRICES AS SELECT m.isin,p.trade_date,p.series,p.prev_close,p.open_price,p.high_price,p.low_price,p.last_price,p.close_price,p.vwap,p.volume,p.turnover,p.trades,p.deliverable_volume,p.delivery_ratio,p.batch_id,p.row_no
FROM SILVER.PRICE_BATCH p JOIN SILVER.COMPANY_BATCH m ON p.batch_id=m.batch_id AND p.symbol=m.symbol AND p.series=m.series;

-- sql/gold/05_views.sql
USE ROLE SYSADMIN;
USE DATABASE NIFTY50_DB;
CREATE OR REPLACE VIEW GOLD.DIM_DATE COPY GRANTS AS
SELECT DISTINCT trade_date, YEAR(trade_date) AS yr, QUARTER(trade_date) AS qtr, MONTH(trade_date) AS mon FROM GOLD.FACT_STOCK_DAILY;
CREATE OR REPLACE VIEW GOLD.DIM_SECTOR COPY GRANTS AS SELECT DISTINCT industry FROM GOLD.DIM_COMPANY WHERE is_current;
CREATE OR REPLACE VIEW GOLD.STOCK_PERFORMANCE COPY GRANTS AS
WITH daily AS (
 SELECT f.*,c.symbol,c.company,c.industry,
 f.close_price::FLOAT/NULLIF(LAG(f.close_price) OVER(PARTITION BY f.isin,f.series ORDER BY trade_date),0)-1 AS daily_return
 FROM GOLD.FACT_STOCK_DAILY f JOIN GOLD.DIM_COMPANY c ON f.isin=c.isin AND c.is_current
)
SELECT daily.*,
 AVG(close_price) OVER(PARTITION BY isin,series ORDER BY trade_date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW) AS sma20,
 STDDEV_SAMP(daily_return) OVER(PARTITION BY isin,series ORDER BY trade_date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW) AS volatility20,
 DENSE_RANK() OVER(PARTITION BY trade_date ORDER BY daily_return DESC NULLS LAST) AS daily_rank
FROM daily;
CREATE OR REPLACE VIEW GOLD.FACT_SECTOR_DAILY COPY GRANTS AS
SELECT trade_date, industry, COUNT(daily_return) AS observations, AVG(daily_return) AS sector_return, SUM(volume) AS total_volume
FROM GOLD.STOCK_PERFORMANCE GROUP BY trade_date, industry;
CREATE OR REPLACE VIEW GOLD.PERIOD_RETURNS COPY GRANTS AS
SELECT isin,series,'MONTH' AS frequency,DATE_TRUNC('month',trade_date) AS period_start,EXP(SUM(LN(1+daily_return)))-1 AS period_return
FROM GOLD.STOCK_PERFORMANCE GROUP BY 1,2,4
UNION ALL
SELECT isin,series,'YEAR',DATE_TRUNC('year',trade_date),EXP(SUM(LN(1+daily_return)))-1
FROM GOLD.STOCK_PERFORMANCE GROUP BY 1,2,4;
CREATE OR REPLACE VIEW GOLD.PORTFOLIO_SUMMARY COPY GRANTS AS
SELECT strategy,MAX(trade_date) AS last_day, MAX_BY(nav,trade_date) AS final_nav, MAX_BY(hold_nav,trade_date) AS final_hold_nav, SUM(fee) AS total_fees, COUNT_IF(rebalance) AS trades
FROM GOLD.PORTFOLIO_DAILY GROUP BY strategy;
CREATE OR REPLACE VIEW GOLD.FACT_STOCK_PERFORMANCE AS
SELECT p.*,
 AVG(close_price) OVER(PARTITION BY isin,series ORDER BY trade_date ROWS BETWEEN 49 PRECEDING AND CURRENT ROW) sma50,
 AVG(close_price) OVER(PARTITION BY isin,series ORDER BY trade_date ROWS BETWEEN 199 PRECEDING AND CURRENT ROW) sma200,
 close_price::FLOAT / FIRST_VALUE(close_price) OVER(PARTITION BY isin,series ORDER BY trade_date)-1 cumulative_return,
 close_price::FLOAT / MAX(close_price) OVER(PARTITION BY isin,series ORDER BY trade_date ROWS UNBOUNDED PRECEDING)-1 drawdown,
 AVG(daily_return) OVER(PARTITION BY isin,series ORDER BY trade_date ROWS BETWEEN 19 PRECEDING AND CURRENT ROW)
 *SQRT(252)/NULLIF(volatility20,0) AS sharpe20_zero_rf,
 daily_return / NULLIF(COUNT(daily_return) OVER(PARTITION BY industry,trade_date),0) sector_contribution
FROM GOLD.STOCK_PERFORMANCE p;
CREATE OR REPLACE VIEW GOLD.DIM_MARKET_ERA AS
SELECT trade_date,FLOOR(yr/10)*10 AS decade_start FROM GOLD.DIM_DATE;
CREATE OR REPLACE VIEW GOLD.FACT_PORTFOLIO_DAILY AS SELECT * FROM GOLD.PORTFOLIO_DAILY;
CREATE OR REPLACE VIEW GOLD.FACT_PORTFOLIO_HOLDINGS AS
SELECT p.run_id,p.strategy,p.trade_date,f.key::VARCHAR industry,f.value::FLOAT allocation,p.nav*f.value::FLOAT sector_value
FROM GOLD.PORTFOLIO_DAILY p,LATERAL FLATTEN(INPUT=>p.weights) f;
CREATE OR REPLACE VIEW GOLD.FACT_REBALANCING AS SELECT * FROM GOLD.PORTFOLIO_DAILY WHERE rebalance;
CREATE OR REPLACE VIEW GOLD.FACT_TRANSACTION_COST AS SELECT run_id,strategy,trade_date,fee FROM GOLD.FACT_REBALANCING;

-- sql/audit/07_audit_views.sql
USE ROLE SYSADMIN;
USE DATABASE NIFTY50_DB;
CREATE OR REPLACE VIEW AUDIT.FILE_AUDIT COPY GRANTS AS
SELECT run_id,batch_id,message AS file_name,row_count_value AS rows_loaded,event_time
FROM AUDIT.N50_EVENTS WHERE step_name='BRONZE' AND status='LOADED';
CREATE OR REPLACE VIEW AUDIT.REJECTED_RECORDS COPY GRANTS AS
SELECT * FROM AUDIT.N50_CHANGES WHERE layer_name='SILVER' AND action_type<>'NORMALIZED';
CREATE OR REPLACE VIEW AUDIT.DATA_QUALITY_LOG COPY GRANTS AS
SELECT batch_id,entity,action_type,COUNT(*) AS record_count FROM AUDIT.N50_CHANGES
WHERE layer_name='SILVER' GROUP BY 1,2,3;
CREATE OR REPLACE VIEW AUDIT.DATA_LINEAGE COPY GRANTS AS
SELECT g.run_id,g.batch_id,g.entity,g.record_key AS gold_key,g.action_type,s.record_key AS source_location,
 s.before_value AS original_fields,s.after_value AS normalized_fields,g.before_value AS prior_gold,g.after_value AS incoming_gold
FROM AUDIT.N50_CHANGES g JOIN AUDIT.N50_CHANGES s
 ON g.run_id=s.run_id AND g.entity=s.entity AND g.after_value:ROW_NO::NUMBER=s.after_value:ROW_NO::NUMBER
WHERE g.layer_name='GOLD' AND s.layer_name='SILVER';
GRANT SELECT ON TABLE GOLD.PORTFOLIO_DAILY TO ROLE NIFTY50_ANALYST;
GRANT SELECT ON TABLE AUDIT.N50_EVENTS TO ROLE NIFTY50_AUDITOR;
GRANT SELECT ON TABLE AUDIT.N50_CHANGES TO ROLE NIFTY50_AUDITOR;
GRANT SELECT ON TABLE AUDIT.N50_EVENTS TO ROLE NIFTY50_DEVELOPER;
GRANT SELECT ON VIEW GOLD.DIM_DATE TO ROLE NIFTY50_ANALYST;
GRANT SELECT ON VIEW GOLD.DIM_SECTOR TO ROLE NIFTY50_ANALYST;
GRANT SELECT ON VIEW GOLD.STOCK_PERFORMANCE TO ROLE NIFTY50_ANALYST;
GRANT SELECT ON VIEW GOLD.FACT_SECTOR_DAILY TO ROLE NIFTY50_ANALYST;
GRANT SELECT ON VIEW GOLD.PERIOD_RETURNS TO ROLE NIFTY50_ANALYST;
GRANT SELECT ON VIEW GOLD.PORTFOLIO_SUMMARY TO ROLE NIFTY50_ANALYST;
GRANT SELECT ON VIEW AUDIT.FILE_AUDIT TO ROLE NIFTY50_AUDITOR;
GRANT SELECT ON VIEW AUDIT.REJECTED_RECORDS TO ROLE NIFTY50_AUDITOR;
GRANT SELECT ON VIEW AUDIT.DATA_QUALITY_LOG TO ROLE NIFTY50_AUDITOR;
GRANT SELECT ON VIEW AUDIT.DATA_LINEAGE TO ROLE NIFTY50_AUDITOR;
CREATE OR REPLACE VIEW AUDIT.STEP_AUDIT AS SELECT * FROM AUDIT.N50_EVENTS WHERE step_name<>'PIPELINE';
CREATE OR REPLACE VIEW AUDIT.LAYER_AUDIT AS
SELECT run_id,batch_id,step_name,status,message,row_count_value,event_time FROM AUDIT.STEP_AUDIT
WHERE step_name IN ('BRONZE','SILVER','GOLD','PORTFOLIO');
CREATE OR REPLACE VIEW AUDIT.DQ_RULE_LOG AS SELECT * FROM AUDIT.DATA_QUALITY_LOG;
CREATE OR REPLACE VIEW AUDIT.DQ_REJECTED_ROWS AS SELECT * FROM AUDIT.REJECTED_RECORDS;
CREATE OR REPLACE VIEW AUDIT.CHANGE_LOG AS SELECT * FROM AUDIT.N50_CHANGES;
CREATE OR REPLACE VIEW AUDIT.ERROR_LOG AS SELECT * FROM AUDIT.PIPELINE_RUN WHERE RUN_STATUS='FAILED';
GRANT SELECT ON VIEW AUDIT.STEP_AUDIT TO ROLE NIFTY50_AUDITOR;
GRANT SELECT ON VIEW AUDIT.LAYER_AUDIT TO ROLE NIFTY50_AUDITOR;
GRANT SELECT ON VIEW AUDIT.DQ_RULE_LOG TO ROLE NIFTY50_AUDITOR;
GRANT SELECT ON VIEW AUDIT.DQ_REJECTED_ROWS TO ROLE NIFTY50_AUDITOR;
GRANT SELECT ON VIEW AUDIT.CHANGE_LOG TO ROLE NIFTY50_AUDITOR;
GRANT SELECT ON VIEW AUDIT.ERROR_LOG TO ROLE NIFTY50_AUDITOR;
GRANT SELECT ON VIEW GOLD.FACT_STOCK_PERFORMANCE TO ROLE NIFTY50_ANALYST;
GRANT SELECT ON VIEW GOLD.DIM_MARKET_ERA TO ROLE NIFTY50_ANALYST;
GRANT SELECT ON VIEW GOLD.FACT_PORTFOLIO_DAILY TO ROLE NIFTY50_ANALYST;
GRANT SELECT ON VIEW GOLD.FACT_PORTFOLIO_HOLDINGS TO ROLE NIFTY50_ANALYST;
GRANT SELECT ON VIEW GOLD.FACT_REBALANCING TO ROLE NIFTY50_ANALYST;
GRANT SELECT ON VIEW GOLD.FACT_TRANSACTION_COST TO ROLE NIFTY50_ANALYST;

-- sql/procedures/08_pipeline.sql
-- Generated by python/build.py. Edit the Python sources and rebuild for code changes.
USE ROLE SYSADMIN;
USE DATABASE NIFTY50_DB;
CREATE OR REPLACE PROCEDURE UTIL.RUN_N50(BATCH VARCHAR)
RETURNS VARCHAR
LANGUAGE PYTHON
RUNTIME_VERSION='3.11'
PACKAGES=('snowflake-snowpark-python')
HANDLER='run'
EXECUTE AS OWNER
AS
$$
def simulate(rows, strategies, capital=100000.0, threshold=0.05, bps=10, frequency='MONTHLY'):
    """Sector baskets, calendar review, proportional trading fees."""
    if capital<=0 or not 0<=threshold<=1 or not 0<=bps<10000:
        raise ValueError('Invalid simulation inputs')
    if frequency not in ('MONTHLY','QUARTERLY'):
        raise ValueError('Unknown frequency')
    dates={}
    for day,sector,ret in rows:
        if ret is not None:
            dates.setdefault(str(day),{})[sector]=float(ret)
    for name,sectors in strategies.items():
        if not sectors or len(set(sectors))!=len(sectors):
            raise ValueError('Invalid basket')
        n=len(sectors)
        month=None
        for day in sorted(dates):
            returns=dates[day]
            fee=0.0
            if month is None:
                if not all(s in returns for s in sectors):
                    continue
                live=[capital/n]*n
                hold=live.copy()
            else:
                for i,s in enumerate(sectors):
                    live[i]*=1+returns.get(s,0)
                    hold[i]*=1+returns.get(s,0)
            nav=sum(live)
            period=day[:7] if frequency=='MONTHLY' else (day[:4],(int(day[5:7])-1)//3)
            trade=bool(month and period!=month and max(abs(v/nav-1/n) for v in live)>=threshold)
            if trade:
                fee=sum(abs(v-nav/n) for v in live)*bps/10000
                live=[(nav-fee)/n]*n
            month=period
            yield [name,day,sum(live),sum(hold),trade,fee,dict(zip(sectors,[v/sum(live) for v in live]))]

STRATEGIES={'CORE4_EQUAL': ['IT', 'PHARMA', 'FINANCIAL SERVICES', 'ENERGY'], 'IT_HC_5050': ['IT', 'PHARMA']}
COLS=['prev_close', 'open_price', 'high_price', 'low_price', 'last_price', 'close_price', 'vwap', 'volume', 'turnover', 'trades', 'deliverable_volume', 'delivery_ratio']
import re, uuid, json
def run(session,batch):
    if not re.fullmatch('[A-Z][A-Z0-9_]{0,39}',batch or ''):
        raise ValueError('Use an uppercase batch folder like B001')
    rid=str(uuid.uuid4())
    def q(stmt,params=None):
        return session.sql(stmt,params=params).collect()
    def val(stmt):
        return q(stmt)[0][0]
    def log(step,status,count=None,msg=None):
        q("INSERT INTO AUDIT.N50_EVENTS(run_id,batch_id,step_name,status,row_count_value,message) VALUES(?,?,?,?,?,?)",
          [rid,batch,step,status,count,msg])
    def event(status,error=None):
        q("""INSERT INTO AUDIT.PIPELINE_RUN (RUN_ID,PIPELINE_NAME,BATCH_ID,RUN_STATUS,ERROR_MESSAGE,COMMENTS)
            VALUES(?,'NIFTY50_DAILY',?,?,?,?)""",[rid,batch,status,error,step])
    step='REGISTER'
    q('BEGIN TRANSACTION')
    event('STARTED')
    q('COMMIT')
    q('BEGIN TRANSACTION')
    try:
        q("UPDATE UTIL.N50_CONTROL SET generation=generation+1 WHERE lock_id=1")
        if val(f"SELECT COUNT(*) FROM AUDIT.N50_EVENTS WHERE batch_id='{batch}' AND step_name='PIPELINE' AND status='SUCCEEDED'"):
            event('SKIPPED')
            q('COMMIT')
            return 'SKIPPED completed batch '+batch
        log('PIPELINE','STARTED')
        step='BRONZE'
        for table,file,n in [('COMPANIES_RAW','stock_metadata.csv',5),('PRICES_RAW','NIFTY50_all.csv',15)]:
            fields=','.join('t.$'+str(i) for i in range(1,n+1))
            q(f"""COPY INTO BRONZE.{table} FROM
                (SELECT '{batch}', METADATA$FILENAME,METADATA$FILE_ROW_NUMBER,{fields}
                 FROM @UTIL.N50_INPUT/{batch}/ t)
                 FILES=('{file}') FILE_FORMAT=(FORMAT_NAME='NIFTY50_DB.UTIL.N50_CSV')
                 ON_ERROR='ABORT_STATEMENT' FORCE=FALSE""")
            count=val(f"SELECT COUNT(*) FROM BRONZE.{table} WHERE batch_id='{batch}'")
            if count==0: raise ValueError('Missing or empty file '+file)
            log('BRONZE','LOADED',count,file)
        step='SILVER'
        for entity,raw in [('COMPANY','COMPANIES_RAW'),('PRICE','PRICES_RAW')]:
            view='SILVER.'+entity+'_CHECK'
            dest='SILVER.'+entity+'_BATCH'
            q(f"""INSERT INTO AUDIT.N50_CHANGES
                SELECT '{rid}','{batch}','SILVER','{entity}',r.source_file||'#'||r.row_no::VARCHAR,
                COALESCE(v.reason,'NORMALIZED'),OBJECT_CONSTRUCT_KEEP_NULL(r.*),OBJECT_CONSTRUCT_KEEP_NULL(v.*),CURRENT_TIMESTAMP()
                FROM BRONZE.{raw} r JOIN {view} v ON v.batch_id=r.batch_id AND v.row_no=r.row_no
                WHERE r.batch_id='{batch}'""")
            q(f"INSERT INTO {dest} SELECT * EXCLUDE(reason) FROM {view} WHERE batch_id='{batch}' AND reason IS NULL")
            accepted=val(f"SELECT COUNT(*) FROM {dest} WHERE batch_id='{batch}'")
            rejected=val(f"SELECT COUNT(*) FROM BRONZE.{raw} WHERE batch_id='{batch}'")-accepted
            log('SILVER','ACCEPTED',accepted,entity)
            log('SILVER','REJECTED',rejected,entity)
            if entity=='COMPANY' and (rejected or not accepted):
                raise ValueError('Invalid company snapshot. Inspect the staged master and retry with a fresh folder.')
        log('SILVER','RECONCILED',accepted+rejected,'PRICE')
        step='GOLD_COMPANY' 
        ts=val("SELECT TO_VARCHAR(SYSDATE(),'YYYY-MM-DD HH24:MI:SS.FF9')")
        stamp=f"TO_TIMESTAMP_NTZ('{ts}','YYYY-MM-DD HH24:MI:SS.FF9')"
        src=f"(SELECT * FROM SILVER.COMPANY_BATCH WHERE batch_id='{batch}')"
        dim='GOLD.DIM_COMPANY'
        diff='(d.industry<>s.industry OR d.symbol<>s.symbol OR d.series<>s.series)'
        q(f"""INSERT INTO AUDIT.N50_CHANGES
          SELECT '{rid}','{batch}','GOLD','COMPANY',s.isin,
          CASE WHEN d.isin IS NULL THEN 'INSERT' WHEN {diff} THEN 'TYPE2' ELSE 'TYPE1' END,
          IFF(d.isin IS NULL,NULL,OBJECT_CONSTRUCT_KEEP_NULL(d.*)),OBJECT_CONSTRUCT_KEEP_NULL(s.*),CURRENT_TIMESTAMP()
          FROM {src} s LEFT JOIN {dim} d ON d.isin=s.isin AND d.is_current
          WHERE d.isin IS NULL OR {diff} OR d.company<>s.company""")
        q(f"""UPDATE {dim} d SET valid_to={stamp},is_current=FALSE FROM {src} s
          WHERE d.isin=s.isin AND d.is_current AND {diff}""")
        q(f"""UPDATE {dim} d SET company=s.company,batch_id=s.batch_id FROM {src} s
          WHERE d.isin=s.isin AND d.is_current AND d.company<>s.company""")
        q(f"""INSERT INTO {dim} SELECT UUID_STRING(),s.isin,s.symbol,s.company,s.industry,s.series,
          {stamp},NULL,TRUE,s.batch_id FROM {src} s
          WHERE NOT EXISTS(SELECT 1 FROM {dim} d WHERE d.isin=s.isin AND d.is_current)""")
        step='GOLD_PRICES'
        src=f"(SELECT * FROM GOLD.INCOMING_PRICES WHERE batch_id='{batch}')"
        fact='GOLD.FACT_STOCK_DAILY'
        key='d.isin=s.isin AND d.trade_date=s.trade_date AND d.series=s.series'
        changed=' OR '.join('d.'+c+' IS DISTINCT FROM s.'+c for c in COLS)
        q(f"""INSERT INTO AUDIT.N50_CHANGES
          SELECT '{rid}','{batch}','GOLD','PRICE',s.isin||'/'||TO_CHAR(s.trade_date,'YYYY-MM-DD')||'/'||s.series,
          IFF(d.isin IS NULL,'INSERT','UPDATE'),IFF(d.isin IS NULL,NULL,OBJECT_CONSTRUCT_KEEP_NULL(d.*)),
          OBJECT_CONSTRUCT_KEEP_NULL(s.*),CURRENT_TIMESTAMP()
          FROM {src} s LEFT JOIN {fact} d ON {key} WHERE d.isin IS NULL OR {changed}""")
        q(f"""MERGE INTO {fact} d USING {src} s ON {key}
          WHEN MATCHED AND ({changed}) THEN UPDATE ALL BY NAME
          WHEN NOT MATCHED THEN INSERT ALL BY NAME""")
        log('GOLD','CHANGED',val(f"SELECT COUNT(*) FROM AUDIT.N50_CHANGES WHERE run_id='{rid}' AND layer_name='GOLD'"))
        if val("""SELECT COUNT(*) FROM (SELECT isin FROM GOLD.DIM_COMPANY GROUP BY isin
                   HAVING SUM(IFF(is_current,1,0))<>1)"""):
            raise ValueError('Dimension uniqueness invariant failed')
        if val("""SELECT COUNT(*) FROM (SELECT isin,trade_date,series FROM GOLD.FACT_STOCK_DAILY
                   GROUP BY 1,2,3 HAVING COUNT(*)>1)"""):
            raise ValueError('Duplicate fact key')
        step='PORTFOLIO' 
        rows=q('SELECT trade_date,industry,sector_return FROM GOLD.FACT_SECTOR_DAILY ORDER BY trade_date')
        config=q("SELECT strategy,sector,initial_nav,threshold,cost_bps,review_frequency FROM GOLD.DIM_STRATEGY ORDER BY strategy,sector")
        baskets={}
        for name,sector,capital,threshold,bps,frequency in config:
            settings=(capital,threshold,bps,frequency)
            params,items=baskets.setdefault(name,(settings,[]))
            if params!=settings:
                raise ValueError("Inconsistent strategy parameters")
            items.append(sector)
        if not baskets:
            raise ValueError("Missing strategy definitions")
        result=[]
        for name,(params,items) in baskets.items():
            result.extend(simulate(rows,{name:items},*params))
        q('DELETE FROM GOLD.PORTFOLIO_DAILY')
        for i in range(0,len(result),500):
            q("""INSERT INTO GOLD.PORTFOLIO_DAILY
              SELECT ?, f.value[0]::VARCHAR,TO_DATE(f.value[1]::VARCHAR,'YYYY-MM-DD'),f.value[2]::FLOAT,f.value[3]::FLOAT,
              f.value[4]::BOOLEAN,f.value[5]::FLOAT,f.value[6]
              FROM TABLE(FLATTEN(INPUT=>PARSE_JSON(?))) f""",[rid,json.dumps(result[i:i+500])])
        log(step,'PUBLISHED',len(result))
        q("UPDATE UTIL.N50_CONTROL SET last_batch=?,high_water_date=(SELECT MAX(trade_date) FROM GOLD.FACT_STOCK_DAILY) WHERE lock_id=1",[batch])
        log('PIPELINE','SUCCEEDED')
        event('SUCCESS')
        q('COMMIT')
        return 'SUCCEEDED '+rid
    except Exception as e:
        q('ROLLBACK')
        q('BEGIN TRANSACTION')
        event('FAILED',step+' / '+type(e).__name__+' (see query history)')
        log(step,'FAILED',msg=type(e).__name__+'; transaction rolled back. See CALL error.')
        q('COMMIT')
        raise

$$;
GRANT USAGE ON PROCEDURE UTIL.RUN_N50(VARCHAR) TO ROLE NIFTY50_PIPELINE_ROLE;
GRANT USAGE ON PROCEDURE UTIL.RUN_N50(VARCHAR) TO ROLE NIFTY50_DEVELOPER;

-- ai_ready/consumption_views.sql
USE ROLE SYSADMIN;
USE DATABASE NIFTY50_DB;
CREATE OR REPLACE SECURE VIEW GOLD.AI_STOCK_HISTORY AS
SELECT trade_date,symbol,industry,close_price,volume,daily_return,sma20,sma50,sma200,drawdown,volatility20
FROM GOLD.FACT_STOCK_PERFORMANCE;
CREATE OR REPLACE SECURE VIEW GOLD.AI_SECTOR_HISTORY AS
SELECT trade_date,industry,sector_return,observations FROM GOLD.FACT_SECTOR_DAILY;
CREATE OR REPLACE SECURE VIEW GOLD.AI_PORTFOLIO AS
SELECT strategy,trade_date,nav,hold_nav,fee,rebalance FROM GOLD.PORTFOLIO_DAILY;
GRANT SELECT ON VIEW GOLD.AI_STOCK_HISTORY TO ROLE NIFTY50_AI_READER;
GRANT SELECT ON VIEW GOLD.AI_SECTOR_HISTORY TO ROLE NIFTY50_AI_READER;
GRANT SELECT ON VIEW GOLD.AI_PORTFOLIO TO ROLE NIFTY50_AI_READER;
