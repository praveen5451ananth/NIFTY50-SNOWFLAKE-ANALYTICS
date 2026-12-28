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