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
