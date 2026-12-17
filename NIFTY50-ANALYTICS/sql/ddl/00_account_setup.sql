
-- =============================================================================
-- DDL 00 | ACCOUNT-LEVEL SETUP
-- Project : NIFTY50 Stock Market Analytics
-- Environment : DEV
-- Execute as : ACCOUNTADMIN
-- =============================================================================

USE ROLE ACCOUNTADMIN;

-- 1. Create project warehouse
CREATE WAREHOUSE IF NOT EXISTS NIFTY50_WH
    WAREHOUSE_SIZE = 'XSMALL'
    AUTO_SUSPEND = 60
    AUTO_RESUME = TRUE
    INITIALLY_SUSPENDED = TRUE
    COMMENT = 'NIFTY50 development and batch processing warehouse';

-- 2. Grant warehouse access to project roles
GRANT USAGE ON WAREHOUSE NIFTY50_WH
    TO ROLE PROJECT_ADMIN;

GRANT USAGE ON WAREHOUSE NIFTY50_WH
    TO ROLE DATA_INGESTION;

GRANT USAGE ON WAREHOUSE NIFTY50_WH
    TO ROLE DATA_ENGINEER;

GRANT USAGE ON WAREHOUSE NIFTY50_WH
    TO ROLE DATA_ANALYST;

GRANT USAGE ON WAREHOUSE NIFTY50_WH
    TO ROLE BI_DEVELOPER;

-- 3. Verify warehouse
SHOW WAREHOUSES LIKE 'NIFTY50_WH';

-- 4. Verify grants
SHOW GRANTS ON WAREHOUSE NIFTY50_WH;
