-- ONLY in an isolated demo account/database after generating demo folders.
-- These intentionally change sample data. Never run on the historical B001 dataset.
USE ROLE SYSADMIN;
USE WAREHOUSE NIFTY50_WH;
USE DATABASE NIFTY50_DB;
CALL UTIL.RUN_N50('DEMO1');
CALL UTIL.RUN_N50('DEMO2');
CALL UTIL.RUN_N50('DEMO2'); -- SKIPPED
CALL UTIL.RUN_N50('DEMO3');
SELECT batch_id,entity,action_type,COUNT(*) FROM AUDIT.N50_CHANGES WHERE layer_name='GOLD' GROUP BY 1,2,3 ORDER BY 1;
-- DEMO2: one TYPE1, one price UPDATE. DEMO3: one TYPE2, one rejected negative volume.
SELECT * FROM GOLD.DIM_COMPANY ORDER BY valid_from;
SELECT * FROM AUDIT.REJECTED_RECORDS;
