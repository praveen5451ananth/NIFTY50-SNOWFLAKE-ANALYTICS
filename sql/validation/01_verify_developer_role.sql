-- Read-only metadata checks. Run each SHOW separately to see both results.
USE ROLE SECURITYADMIN;
-- Expect SYSADMIN in the grantee_name column.
SHOW GRANTS OF ROLE NIFTY50_DEVELOPER;
-- Expect seven USAGE grants: one warehouse, one database, five schemas.
-- Review any additional grants before proceeding. No existing grants are revoked.
SHOW GRANTS TO ROLE NIFTY50_DEVELOPER;
USE ROLE SYSADMIN;

-- Activate developer role
USE ROLE NIFTY50_DEVELOPER;

-- Disable secondary roles
USE SECONDARY ROLES NONE;

-- Set execution context
USE WAREHOUSE NIFTY50_WH;

USE DATABASE NIFTY50_DB;

USE SCHEMA BRONZE;

-- Negative test: CREATE TABLE privilege
--
--CREATE TABLE NIFTY50_DB.BRONZE.TEST_RBAC (
 --   ID NUMBER,
  --  NAME VARCHAR
--);
