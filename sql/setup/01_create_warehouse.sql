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