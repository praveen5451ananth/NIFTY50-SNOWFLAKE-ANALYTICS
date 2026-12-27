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