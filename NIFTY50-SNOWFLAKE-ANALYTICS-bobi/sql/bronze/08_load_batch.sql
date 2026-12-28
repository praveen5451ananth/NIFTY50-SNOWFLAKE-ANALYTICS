-- First upload both CSVs to NIFTY50_DB.UTIL.N50_INPUT under B001/ as SYSADMIN.
USE ROLE SYSADMIN;
USE DATABASE NIFTY50_DB;
USE WAREHOUSE NIFTY50_WH;
LIST @NIFTY50_DB.UTIL.N50_INPUT/B001/;
-- Verify both filenames, including case, before proceeding.
-- If assigned to your login, you can run the CALL as NIFTY50_DEVELOPER instead.
CALL NIFTY50_DB.UTIL.RUN_N50('B001');
