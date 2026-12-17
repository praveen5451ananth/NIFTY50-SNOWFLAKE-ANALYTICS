
-- =============================================================================
-- DDL 04 | GITHUB INTEGRATION
-- Project  : NIFTY50 Stock Market Analytics
-- Account  : New Snowflake AWS Mumbai Account
-- Execute  : ACCOUNTADMIN
--
-- Purpose:
--   1. Configure Snowflake GitHub connectivity.
--   2. Enable Snowflake GitHub App authentication.
--   3. Grant Git integration usage to project roles.
--
-- Authentication:
--   Snowflake GitHub App (OAuth)
-- =============================================================================

USE ROLE ACCOUNTADMIN;

-- =============================================================================
-- 1. CREATE GITHUB API INTEGRATION
-- =============================================================================

CREATE API INTEGRATION IF NOT EXISTS NIFTY50_GITHUB_API
    API_PROVIDER = GIT_HTTPS_API
    API_ALLOWED_PREFIXES = ('https://github.com')
    API_USER_AUTHENTICATION = (
        TYPE = SNOWFLAKE_GITHUB_APP
    )
    ENABLED = TRUE
    COMMENT = 'GitHub integration for NIFTY50 team project';

-- =============================================================================
-- 2. GRANT INTEGRATION ACCESS TO PROJECT ROLES
-- =============================================================================

GRANT USAGE ON INTEGRATION NIFTY50_GITHUB_API
    TO ROLE PROJECT_ADMIN;

GRANT USAGE ON INTEGRATION NIFTY50_GITHUB_API
    TO ROLE DATA_INGESTION;

GRANT USAGE ON INTEGRATION NIFTY50_GITHUB_API
    TO ROLE DATA_ENGINEER;

GRANT USAGE ON INTEGRATION NIFTY50_GITHUB_API
    TO ROLE DATA_ANALYST;

GRANT USAGE ON INTEGRATION NIFTY50_GITHUB_API
    TO ROLE BI_DEVELOPER;

-- =============================================================================
-- 3. VERIFY GITHUB API INTEGRATION
-- =============================================================================

SHOW API INTEGRATIONS LIKE 'NIFTY50_GITHUB_API';

DESC API INTEGRATION NIFTY50_GITHUB_API;

-- =============================================================================
-- 4. VERIFY ROLE PERMISSIONS
-- =============================================================================

SHOW GRANTS ON INTEGRATION NIFTY50_GITHUB_API;

-- =============================================================================
-- END DDL 04
-- =============================================================================
