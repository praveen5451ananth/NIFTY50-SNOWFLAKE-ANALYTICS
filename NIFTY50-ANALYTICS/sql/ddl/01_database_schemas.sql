
-- =============================================================================
-- DDL 01 | DATABASE AND SCHEMAS
-- Project : NIFTY50 Stock Market Analytics
-- Environment : DEV
-- Execute as : ACCOUNTADMIN
-- =============================================================================

USE ROLE ACCOUNTADMIN;

-- 1. Create project database
CREATE DATABASE IF NOT EXISTS NIFTY50_DB
    COMMENT = 'NIFTY50 stock market analytics development database';

-- 2. Create RAW schema
CREATE SCHEMA IF NOT EXISTS NIFTY50_DB.RAW
    COMMENT = 'Raw landing zone for original stock market data';

-- 3. Create CLEAN schema
CREATE SCHEMA IF NOT EXISTS NIFTY50_DB.CLEAN
    COMMENT = 'Cleaned and transformed stock market data';

-- 4. Create ANALYTICS schema
CREATE SCHEMA IF NOT EXISTS NIFTY50_DB.ANALYTICS
    COMMENT = 'Business analytics and reporting tables';

-- 5. Create STRATEGY schema
CREATE SCHEMA IF NOT EXISTS NIFTY50_DB.STRATEGY
    COMMENT = 'Portfolio strategies and rebalancing simulations';

-- 6. Create UTIL schema
CREATE SCHEMA IF NOT EXISTS NIFTY50_DB.UTIL
    COMMENT = 'Pipeline audit, batch control and data quality';

-- 7. Verify database
SHOW DATABASES LIKE 'NIFTY50_DB';

-- 8. Verify all schemas
SHOW SCHEMAS IN DATABASE NIFTY50_DB;

-- =============================================================================
-- EXPECTED STRUCTURE
--
-- NIFTY50_DB
--    |
--    |-- RAW
--    |-- CLEAN
--    |-- ANALYTICS
--    |-- STRATEGY
--    |-- UTIL
--
-- =============================================================================
