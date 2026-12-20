# NIFTY50 Analytics - Data Dictionary

Database: NIFTY50_DB

Generated at: 2026-12-20T18:04:36.802986+00:00

## ANALYTICS.COMPANY_PERFORMANCE

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| SYMBOL | TEXT | 30.0 | nan | nan | NO |  |
| COMPANY_NAME | TEXT | 200.0 | nan | nan | YES |  |
| CURRENT_SECTOR_CODE | TEXT | 30.0 | nan | nan | YES |  |
| SECTOR_NAME | TEXT | 100.0 | nan | nan | YES |  |
| IS_CURRENT_INDEX_MEMBER | BOOLEAN | nan | nan | nan | YES |  |
| START_DATE | DATE | nan | nan | nan | YES |  |
| END_DATE | DATE | nan | nan | nan | YES |  |
| TRADING_DAYS | NUMBER | nan | 6.0 | 0.0 | YES |  |
| CUMULATIVE_RETURN_PCT | FLOAT | nan | nan | nan | YES |  |
| ENDING_WEALTH_FROM_100 | FLOAT | nan | nan | nan | YES |  |
| CAGR_PCT | FLOAT | nan | nan | nan | YES |  |
| ANNUALIZED_VOLATILITY_PCT | FLOAT | nan | nan | nan | YES |  |
| SHARPE_RATIO | FLOAT | nan | nan | nan | YES |  |
| MAX_DRAWDOWN_PCT | FLOAT | nan | nan | nan | YES |  |
| SHARE_OF_UNIVERSE_TURNOVER_PCT | FLOAT | nan | nan | nan | YES |  |
| SECTOR_RETURN_RANK | NUMBER | nan | 4.0 | 0.0 | YES |  |
| OVERALL_RETURN_RANK | NUMBER | nan | 4.0 | 0.0 | YES |  |
| REFRESHED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## ANALYTICS.SECTOR_ANNUAL_PERFORMANCE

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| TRADE_YEAR | NUMBER | nan | 4.0 | 0.0 | NO |  |
| SECTOR_CODE | TEXT | 30.0 | nan | nan | NO |  |
| SECTOR_NAME | TEXT | 100.0 | nan | nan | YES |  |
| TRADING_DAYS | NUMBER | nan | 5.0 | 0.0 | YES |  |
| ANNUAL_RETURN_PCT | FLOAT | nan | nan | nan | YES |  |
| BENCHMARK_RETURN_PCT | FLOAT | nan | nan | nan | YES |  |
| EXCESS_RETURN_PCT | FLOAT | nan | nan | nan | YES |  |
| ANNUAL_VOLATILITY_PCT | FLOAT | nan | nan | nan | YES |  |
| AVG_TURNOVER_SHARE_PCT | FLOAT | nan | nan | nan | YES |  |
| WEIGHTED_CONTRIBUTION_PCT | FLOAT | nan | nan | nan | YES |  |
| WORST_DRAWDOWN_PCT | FLOAT | nan | nan | nan | YES |  |
| RETURN_RANK_IN_YEAR | NUMBER | nan | 3.0 | 0.0 | YES |  |
| REFRESHED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## ANALYTICS.SECTOR_DAILY_PERFORMANCE

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| TRADE_DATE | DATE | nan | nan | nan | NO |  |
| TRADE_YEAR | NUMBER | nan | 4.0 | 0.0 | NO |  |
| SECTOR_CODE | TEXT | 30.0 | nan | nan | NO |  |
| SECTOR_NAME | TEXT | 100.0 | nan | nan | YES |  |
| ACTIVE_STOCKS | NUMBER | nan | 5.0 | 0.0 | YES |  |
| SECTOR_DAILY_RETURN | FLOAT | nan | nan | nan | YES |  |
| MARKET_EW_RETURN | FLOAT | nan | nan | nan | YES |  |
| EXCESS_RETURN | FLOAT | nan | nan | nan | YES |  |
| SECTOR_TURNOVER_INR | NUMBER | nan | 38.0 | 2.0 | YES |  |
| MARKET_TURNOVER_INR | NUMBER | nan | 38.0 | 2.0 | YES |  |
| TURNOVER_SHARE | FLOAT | nan | nan | nan | YES |  |
| WEIGHTED_CONTRIBUTION | FLOAT | nan | nan | nan | YES |  |
| CUMULATIVE_WEALTH_INDEX | FLOAT | nan | nan | nan | YES |  |
| BENCHMARK_WEALTH_INDEX | FLOAT | nan | nan | nan | YES |  |
| DRAWDOWN | FLOAT | nan | nan | nan | YES |  |
| REFRESHED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## ANALYTICS.SECTOR_ERA_PERFORMANCE

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| ERA_ID | NUMBER | nan | 3.0 | 0.0 | NO |  |
| ERA_NAME | TEXT | 100.0 | nan | nan | YES |  |
| SECTOR_CODE | TEXT | 30.0 | nan | nan | NO |  |
| SECTOR_NAME | TEXT | 100.0 | nan | nan | YES |  |
| FIRST_DATE | DATE | nan | nan | nan | YES |  |
| LAST_DATE | DATE | nan | nan | nan | YES |  |
| TRADING_DAYS | NUMBER | nan | 6.0 | 0.0 | YES |  |
| CUMULATIVE_RETURN_PCT | FLOAT | nan | nan | nan | YES |  |
| CAGR_PCT | FLOAT | nan | nan | nan | YES |  |
| BENCHMARK_RETURN_PCT | FLOAT | nan | nan | nan | YES |  |
| ANNUAL_VOLATILITY_PCT | FLOAT | nan | nan | nan | YES |  |
| AVG_TURNOVER_SHARE_PCT | FLOAT | nan | nan | nan | YES |  |
| WEIGHTED_IMPACT_PCT | FLOAT | nan | nan | nan | YES |  |
| REFRESHED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## ANALYTICS.SECTOR_SCORECARD

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| SECTOR_CODE | TEXT | 30.0 | nan | nan | NO |  |
| SECTOR_NAME | TEXT | 100.0 | nan | nan | YES |  |
| START_DATE | DATE | nan | nan | nan | YES |  |
| END_DATE | DATE | nan | nan | nan | YES |  |
| TRADING_DAYS | NUMBER | nan | 6.0 | 0.0 | YES |  |
| ENDING_WEALTH_FROM_100 | FLOAT | nan | nan | nan | YES |  |
| CAGR_PCT | FLOAT | nan | nan | nan | YES |  |
| ANNUALIZED_VOLATILITY_PCT | FLOAT | nan | nan | nan | YES |  |
| SHARPE_RATIO | FLOAT | nan | nan | nan | YES |  |
| MAX_DRAWDOWN_PCT | FLOAT | nan | nan | nan | YES |  |
| BEST_DAY_PCT | FLOAT | nan | nan | nan | YES |  |
| WORST_DAY_PCT | FLOAT | nan | nan | nan | YES |  |
| AVG_TURNOVER_SHARE_PCT | FLOAT | nan | nan | nan | YES |  |
| CUMULATIVE_WEIGHTED_IMPACT_PCT | FLOAT | nan | nan | nan | YES |  |
| REFRESHED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## ANALYTICS.V_IT_VS_HEALTHCARE_ANNUAL

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| TRADE_YEAR | NUMBER | nan | 4.0 | 0.0 | NO |  |
| IT_ANNUAL_RETURN_PCT | FLOAT | nan | nan | nan | YES |  |
| HEALTHCARE_ANNUAL_RETURN_PCT | FLOAT | nan | nan | nan | YES |  |
| IT_VOLATILITY_PCT | FLOAT | nan | nan | nan | YES |  |
| HEALTHCARE_VOLATILITY_PCT | FLOAT | nan | nan | nan | YES |  |
| IT_BENCHMARK_RETURN_PCT | FLOAT | nan | nan | nan | YES |  |
| HEALTHCARE_BENCHMARK_RETURN_PCT | FLOAT | nan | nan | nan | YES |  |

## ANALYTICS.V_IT_VS_HEALTHCARE_ERA

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| ERA_ID | NUMBER | nan | 3.0 | 0.0 | NO |  |
| ERA_NAME | TEXT | 100.0 | nan | nan | YES |  |
| SECTOR_CODE | TEXT | 30.0 | nan | nan | NO |  |
| SECTOR_NAME | TEXT | 100.0 | nan | nan | YES |  |
| FIRST_DATE | DATE | nan | nan | nan | YES |  |
| LAST_DATE | DATE | nan | nan | nan | YES |  |
| TRADING_DAYS | NUMBER | nan | 6.0 | 0.0 | YES |  |
| CUMULATIVE_RETURN_PCT | FLOAT | nan | nan | nan | YES |  |
| CAGR_PCT | FLOAT | nan | nan | nan | YES |  |
| BENCHMARK_RETURN_PCT | FLOAT | nan | nan | nan | YES |  |
| ANNUAL_VOLATILITY_PCT | FLOAT | nan | nan | nan | YES |  |
| AVG_TURNOVER_SHARE_PCT | FLOAT | nan | nan | nan | YES |  |
| WEIGHTED_IMPACT_PCT | FLOAT | nan | nan | nan | YES |  |
| REFRESHED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |

## ANALYTICS.V_IT_VS_HEALTHCARE_SCORECARD

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| SECTOR_CODE | TEXT | 30.0 | nan | nan | NO |  |
| SECTOR_NAME | TEXT | 100.0 | nan | nan | YES |  |
| START_DATE | DATE | nan | nan | nan | YES |  |
| END_DATE | DATE | nan | nan | nan | YES |  |
| TRADING_DAYS | NUMBER | nan | 6.0 | 0.0 | YES |  |
| ENDING_WEALTH_FROM_100 | FLOAT | nan | nan | nan | YES |  |
| CAGR_PCT | FLOAT | nan | nan | nan | YES |  |
| ANNUALIZED_VOLATILITY_PCT | FLOAT | nan | nan | nan | YES |  |
| SHARPE_RATIO | FLOAT | nan | nan | nan | YES |  |
| MAX_DRAWDOWN_PCT | FLOAT | nan | nan | nan | YES |  |
| BEST_DAY_PCT | FLOAT | nan | nan | nan | YES |  |
| WORST_DAY_PCT | FLOAT | nan | nan | nan | YES |  |
| AVG_TURNOVER_SHARE_PCT | FLOAT | nan | nan | nan | YES |  |
| CUMULATIVE_WEIGHTED_IMPACT_PCT | FLOAT | nan | nan | nan | YES |  |
| REFRESHED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |

## CLEAN.DIM_COMPANY

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| COMPANY_SK | NUMBER | nan | 38.0 | 0.0 | NO | NIFTY50_DB.CLEAN.SEQ_COMPANY_SK.NEXTVAL |
| SYMBOL | TEXT | 30.0 | nan | nan | NO |  |
| COMPANY_NAME | TEXT | 200.0 | nan | nan | YES |  |
| ISIN | TEXT | 12.0 | nan | nan | YES |  |
| NSE_INDUSTRY | TEXT | 100.0 | nan | nan | YES |  |
| SECTOR_CODE | TEXT | 30.0 | nan | nan | NO |  |
| IS_INDEX_MEMBER | BOOLEAN | nan | nan | nan | NO |  |
| EFFECTIVE_FROM | DATE | nan | nan | nan | NO |  |
| EFFECTIVE_TO | DATE | nan | nan | nan | NO |  |
| IS_CURRENT | BOOLEAN | nan | nan | nan | NO |  |
| VERSION_NUMBER | NUMBER | nan | 5.0 | 0.0 | NO |  |
| SCD2_HASH | TEXT | 64.0 | nan | nan | NO |  |
| SOURCE_SYSTEM | TEXT | 50.0 | nan | nan | YES |  |
| FIRST_BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| LAST_BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| CREATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |
| UPDATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## CLEAN.DIM_DATE

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| DATE_KEY | NUMBER | nan | 8.0 | 0.0 | NO |  |
| CALENDAR_DATE | DATE | nan | nan | nan | NO |  |
| YEAR | NUMBER | nan | 4.0 | 0.0 | NO |  |
| QUARTER | NUMBER | nan | 1.0 | 0.0 | NO |  |
| MONTH | NUMBER | nan | 2.0 | 0.0 | NO |  |
| MONTH_NAME | TEXT | 10.0 | nan | nan | NO |  |
| DAY_OF_MONTH | NUMBER | nan | 2.0 | 0.0 | NO |  |
| DAY_OF_WEEK_ISO | NUMBER | nan | 1.0 | 0.0 | NO |  |
| DAY_NAME | TEXT | 10.0 | nan | nan | NO |  |
| WEEK_OF_YEAR_ISO | NUMBER | nan | 2.0 | 0.0 | NO |  |
| IS_WEEKEND | BOOLEAN | nan | nan | nan | NO |  |
| FISCAL_YEAR | NUMBER | nan | 4.0 | 0.0 | NO |  |
| FISCAL_QUARTER | NUMBER | nan | 1.0 | 0.0 | NO |  |
| MONTH_START_DATE | DATE | nan | nan | nan | NO |  |
| QUARTER_START_DATE | DATE | nan | nan | nan | NO |  |

## CLEAN.DIM_MARKET_ERA

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| ERA_ID | NUMBER | nan | 3.0 | 0.0 | NO |  |
| ERA_NAME | TEXT | 100.0 | nan | nan | NO |  |
| START_DATE | DATE | nan | nan | nan | NO |  |
| END_DATE | DATE | nan | nan | nan | NO |  |
| UPDATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## CLEAN.DIM_SECTOR

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| SECTOR_CODE | TEXT | 30.0 | nan | nan | NO |  |
| SECTOR_NAME | TEXT | 100.0 | nan | nan | NO |  |
| SECTOR_DESCRIPTION | TEXT | 500.0 | nan | nan | YES |  |
| CREATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |
| UPDATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## CLEAN.FACT_SECTOR_DAILY

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| TRADE_DATE | DATE | nan | nan | nan | NO |  |
| DATE_KEY | NUMBER | nan | 8.0 | 0.0 | NO |  |
| SECTOR_CODE | TEXT | 30.0 | nan | nan | NO |  |
| ACTIVE_STOCKS | NUMBER | nan | 5.0 | 0.0 | NO |  |
| SECTOR_EW_RETURN | FLOAT | nan | nan | nan | YES |  |
| MARKET_EW_RETURN | FLOAT | nan | nan | nan | YES |  |
| MARKET_STOCKS | NUMBER | nan | 5.0 | 0.0 | YES |  |
| SECTOR_TURNOVER_INR | NUMBER | nan | 38.0 | 2.0 | YES |  |
| MARKET_TURNOVER_INR | NUMBER | nan | 38.0 | 2.0 | YES |  |
| TURNOVER_SHARE | FLOAT | nan | nan | nan | YES |  |
| WEIGHTED_CONTRIBUTION | FLOAT | nan | nan | nan | YES |  |
| UPDATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## CLEAN.FACT_STOCK_DAILY

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| TRADE_DATE | DATE | nan | nan | nan | NO |  |
| DATE_KEY | NUMBER | nan | 8.0 | 0.0 | NO |  |
| SYMBOL | TEXT | 30.0 | nan | nan | NO |  |
| SERIES | TEXT | 5.0 | nan | nan | NO |  |
| PREV_CLOSE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| OPEN_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| HIGH_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| LOW_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| LAST_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| CLOSE_PRICE | NUMBER | nan | 18.0 | 4.0 | NO |  |
| VWAP | NUMBER | nan | 18.0 | 4.0 | YES |  |
| VOLUME | NUMBER | nan | 38.0 | 0.0 | YES |  |
| TURNOVER_INR | NUMBER | nan | 38.0 | 2.0 | YES |  |
| TRADES | NUMBER | nan | 38.0 | 0.0 | YES |  |
| DELIVERABLE_VOLUME | NUMBER | nan | 38.0 | 0.0 | YES |  |
| DELIVERABLE_PCT | NUMBER | nan | 9.0 | 4.0 | YES |  |
| DAILY_RETURN | FLOAT | nan | nan | nan | YES |  |
| RETURN_QUALITY | TEXT | 10.0 | nan | nan | NO |  |
| IS_DELETED | BOOLEAN | nan | nan | nan | NO | FALSE |
| ROW_HASH | TEXT | 64.0 | nan | nan | NO |  |
| SOURCE_SYSTEM | TEXT | 50.0 | nan | nan | YES |  |
| SOURCE_FILE | TEXT | 500.0 | nan | nan | YES |  |
| FIRST_BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| LAST_BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| INSERTED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |
| UPDATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## CLEAN.INDUSTRY_SECTOR_MAP

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| INDUSTRY_KEY | TEXT | 100.0 | nan | nan | NO |  |
| NSE_INDUSTRY | TEXT | 100.0 | nan | nan | NO |  |
| SECTOR_CODE | TEXT | 30.0 | nan | nan | NO |  |
| UPDATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## CLEAN.STG_AFFECTED_DATES

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| TRADE_DATE | DATE | nan | nan | nan | NO |  |
| REASON | TEXT | 30.0 | nan | nan | NO |  |
| CAPTURED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |
| PROCESSED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |

## CLEAN.STG_COMPANY

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| SNAPSHOT_DATE | DATE | nan | nan | nan | YES |  |
| SNAPSHOT_TYPE | TEXT | 30.0 | nan | nan | YES |  |
| SYMBOL | TEXT | 30.0 | nan | nan | YES |  |
| SOURCE_SYMBOL | TEXT | 30.0 | nan | nan | YES |  |
| COMPANY_NAME | TEXT | 200.0 | nan | nan | YES |  |
| ISIN | TEXT | 12.0 | nan | nan | YES |  |
| NSE_INDUSTRY | TEXT | 100.0 | nan | nan | YES |  |
| SECTOR_CODE | TEXT | 30.0 | nan | nan | YES |  |
| IS_INDEX_MEMBER | BOOLEAN | nan | nan | nan | YES |  |
| REJECT_REASON | TEXT | 500.0 | nan | nan | YES |  |
| SOURCE_SYSTEM | TEXT | 50.0 | nan | nan | YES |  |
| SOURCE_FILE | TEXT | 500.0 | nan | nan | YES |  |
| FILE_ROW_NUMBER | NUMBER | nan | 18.0 | 0.0 | YES |  |
| FILE_REGISTERED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |
| STAGED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |
| MERGED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |

## CLEAN.STG_COMPANY_CHANGESET

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| SNAPSHOT_DATE | DATE | nan | nan | nan | YES |  |
| SNAPSHOT_TYPE | TEXT | 30.0 | nan | nan | YES |  |
| SYMBOL | TEXT | 30.0 | nan | nan | YES |  |
| NEW_COMPANY_NAME | TEXT | 200.0 | nan | nan | YES |  |
| NEW_ISIN | TEXT | 12.0 | nan | nan | YES |  |
| NEW_NSE_INDUSTRY | TEXT | 100.0 | nan | nan | YES |  |
| NEW_SECTOR_CODE | TEXT | 30.0 | nan | nan | YES |  |
| NEW_IS_INDEX_MEMBER | BOOLEAN | nan | nan | nan | YES |  |
| NEW_SCD2_HASH | TEXT | 64.0 | nan | nan | YES |  |
| CURRENT_SK | NUMBER | nan | 38.0 | 0.0 | YES |  |
| CURRENT_VERSION | NUMBER | nan | 5.0 | 0.0 | YES |  |
| CURRENT_EFFECTIVE_FROM | DATE | nan | nan | nan | YES |  |
| OLD_SCD2_HASH | TEXT | 64.0 | nan | nan | YES |  |
| TYPE1_DIFF | BOOLEAN | nan | nan | nan | YES |  |
| SCD_ACTION | TEXT | 30.0 | nan | nan | YES |  |
| SOURCE_SYSTEM | TEXT | 50.0 | nan | nan | YES |  |

## CLEAN.STG_EOD

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| TRADE_DATE | DATE | nan | nan | nan | YES |  |
| SYMBOL | TEXT | 30.0 | nan | nan | YES |  |
| SOURCE_SYMBOL | TEXT | 30.0 | nan | nan | YES |  |
| SERIES | TEXT | 5.0 | nan | nan | YES |  |
| PREV_CLOSE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| OPEN_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| HIGH_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| LOW_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| LAST_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| CLOSE_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| VWAP | NUMBER | nan | 18.0 | 4.0 | YES |  |
| VOLUME | NUMBER | nan | 38.0 | 0.0 | YES |  |
| TURNOVER_INR | NUMBER | nan | 38.0 | 2.0 | YES |  |
| TRADES | NUMBER | nan | 38.0 | 0.0 | YES |  |
| DELIVERABLE_VOLUME | NUMBER | nan | 38.0 | 0.0 | YES |  |
| DELIVERABLE_PCT | NUMBER | nan | 9.0 | 4.0 | YES |  |
| DAILY_RETURN | FLOAT | nan | nan | nan | YES |  |
| RETURN_QUALITY | TEXT | 10.0 | nan | nan | YES |  |
| RECORD_ACTION | TEXT | 10.0 | nan | nan | YES |  |
| ROW_HASH | TEXT | 64.0 | nan | nan | YES |  |
| DUPLICATE_COUNT | NUMBER | nan | 10.0 | 0.0 | YES |  |
| REJECT_REASON | TEXT | 500.0 | nan | nan | YES |  |
| SOURCE_SYSTEM | TEXT | 50.0 | nan | nan | YES |  |
| SOURCE_FILE | TEXT | 500.0 | nan | nan | YES |  |
| FILE_ROW_NUMBER | NUMBER | nan | 18.0 | 0.0 | YES |  |
| FILE_REGISTERED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |
| STAGED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |
| MERGED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |

## CLEAN.STG_EOD_CHANGESET

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| TRADE_DATE | DATE | nan | nan | nan | YES |  |
| SYMBOL | TEXT | 30.0 | nan | nan | YES |  |
| SERIES | TEXT | 5.0 | nan | nan | YES |  |
| PREV_CLOSE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| OPEN_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| HIGH_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| LOW_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| LAST_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| CLOSE_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| VWAP | NUMBER | nan | 18.0 | 4.0 | YES |  |
| VOLUME | NUMBER | nan | 38.0 | 0.0 | YES |  |
| TURNOVER_INR | NUMBER | nan | 38.0 | 2.0 | YES |  |
| TRADES | NUMBER | nan | 38.0 | 0.0 | YES |  |
| DELIVERABLE_VOLUME | NUMBER | nan | 38.0 | 0.0 | YES |  |
| DELIVERABLE_PCT | NUMBER | nan | 9.0 | 4.0 | YES |  |
| DAILY_RETURN | FLOAT | nan | nan | nan | YES |  |
| RETURN_QUALITY | TEXT | 10.0 | nan | nan | YES |  |
| RECORD_ACTION | TEXT | 10.0 | nan | nan | YES |  |
| ROW_HASH | TEXT | 64.0 | nan | nan | YES |  |
| OLD_ROW_HASH | TEXT | 64.0 | nan | nan | YES |  |
| CHANGE_TYPE | TEXT | 20.0 | nan | nan | YES |  |
| SOURCE_SYSTEM | TEXT | 50.0 | nan | nan | YES |  |
| SOURCE_FILE | TEXT | 500.0 | nan | nan | YES |  |

## CLEAN.SYMBOL_ALIAS

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| OLD_SYMBOL | TEXT | 30.0 | nan | nan | NO |  |
| NEW_SYMBOL | TEXT | 30.0 | nan | nan | NO |  |
| NOTE | TEXT | 200.0 | nan | nan | YES |  |
| UPDATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## CLEAN.VW_STOCK_NORMALIZED

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| TRADE_DATE | DATE | nan | nan | nan | NO |  |
| DATE_KEY | NUMBER | nan | 8.0 | 0.0 | NO |  |
| SERIES | TEXT | 5.0 | nan | nan | NO |  |
| PREV_CLOSE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| OPEN_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| HIGH_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| LOW_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| LAST_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| CLOSE_PRICE | NUMBER | nan | 18.0 | 4.0 | NO |  |
| VWAP | NUMBER | nan | 18.0 | 4.0 | YES |  |
| VOLUME | NUMBER | nan | 38.0 | 0.0 | YES |  |
| TURNOVER_INR | NUMBER | nan | 38.0 | 2.0 | YES |  |
| TRADES | NUMBER | nan | 38.0 | 0.0 | YES |  |
| DELIVERABLE_VOLUME | NUMBER | nan | 38.0 | 0.0 | YES |  |
| DELIVERABLE_PCT | NUMBER | nan | 9.0 | 4.0 | YES |  |
| DAILY_RETURN | FLOAT | nan | nan | nan | YES |  |
| RETURN_QUALITY | TEXT | 10.0 | nan | nan | NO |  |
| IS_DELETED | BOOLEAN | nan | nan | nan | NO |  |
| ROW_HASH | TEXT | 64.0 | nan | nan | NO |  |
| SOURCE_SYSTEM | TEXT | 50.0 | nan | nan | YES |  |
| SOURCE_FILE | TEXT | 500.0 | nan | nan | YES |  |
| FIRST_BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| LAST_BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| INSERTED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |
| UPDATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |
| ORIGINAL_SYMBOL | TEXT | 30.0 | nan | nan | NO |  |
| SYMBOL | TEXT | 30.0 | nan | nan | YES |  |

## CLEAN.V_CORPORATE_ACTIONS_DETECTED

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| TRADE_DATE | DATE | nan | nan | nan | NO |  |
| SYMBOL | TEXT | 30.0 | nan | nan | NO |  |
| COMPANY_NAME | TEXT | 200.0 | nan | nan | YES |  |
| PREV_DAY_CLOSE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| PREV_CLOSE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| CA_ADJ_RATIO | NUMBER | nan | 28.0 | 10.0 | YES |  |
| CORPORATE_ACTION_CHANGE_PCT | NUMBER | nan | 33.0 | 4.0 | YES |  |
| CORPORATE_ACTION_TYPE | TEXT | 33.0 | nan | nan | YES |  |
| LAST_BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |

## CLEAN.V_DIM_COMPANY_CURRENT

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| COMPANY_SK | NUMBER | nan | 38.0 | 0.0 | NO |  |
| SYMBOL | TEXT | 30.0 | nan | nan | NO |  |
| COMPANY_NAME | TEXT | 200.0 | nan | nan | YES |  |
| ISIN | TEXT | 12.0 | nan | nan | YES |  |
| NSE_INDUSTRY | TEXT | 100.0 | nan | nan | YES |  |
| SECTOR_CODE | TEXT | 30.0 | nan | nan | NO |  |
| IS_INDEX_MEMBER | BOOLEAN | nan | nan | nan | NO |  |
| EFFECTIVE_FROM | DATE | nan | nan | nan | NO |  |
| EFFECTIVE_TO | DATE | nan | nan | nan | NO |  |
| IS_CURRENT | BOOLEAN | nan | nan | nan | NO |  |
| VERSION_NUMBER | NUMBER | nan | 5.0 | 0.0 | NO |  |
| SCD2_HASH | TEXT | 64.0 | nan | nan | NO |  |
| SOURCE_SYSTEM | TEXT | 50.0 | nan | nan | YES |  |
| FIRST_BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| LAST_BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| CREATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |
| UPDATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |
| SECTOR_NAME | TEXT | 100.0 | nan | nan | YES |  |

## CLEAN.V_STOCK_DAILY_ENRICHED

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| TRADE_DATE | DATE | nan | nan | nan | NO |  |
| DATE_KEY | NUMBER | nan | 8.0 | 0.0 | NO |  |
| YEAR | NUMBER | nan | 4.0 | 0.0 | YES |  |
| MONTH | NUMBER | nan | 2.0 | 0.0 | YES |  |
| FISCAL_YEAR | NUMBER | nan | 4.0 | 0.0 | YES |  |
| SYMBOL | TEXT | 30.0 | nan | nan | NO |  |
| SERIES | TEXT | 5.0 | nan | nan | NO |  |
| PREV_CLOSE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| OPEN_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| HIGH_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| LOW_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| CLOSE_PRICE | NUMBER | nan | 18.0 | 4.0 | NO |  |
| VWAP | NUMBER | nan | 18.0 | 4.0 | YES |  |
| VOLUME | NUMBER | nan | 38.0 | 0.0 | YES |  |
| TURNOVER_INR | NUMBER | nan | 38.0 | 2.0 | YES |  |
| TRADES | NUMBER | nan | 38.0 | 0.0 | YES |  |
| DELIVERABLE_VOLUME | NUMBER | nan | 38.0 | 0.0 | YES |  |
| DELIVERABLE_PCT | NUMBER | nan | 9.0 | 4.0 | YES |  |
| DAILY_RETURN | FLOAT | nan | nan | nan | YES |  |
| RETURN_QUALITY | TEXT | 10.0 | nan | nan | NO |  |
| CA_ADJ_RATIO | NUMBER | nan | 28.0 | 10.0 | YES |  |
| ADJUSTMENT_FACTOR | FLOAT | nan | nan | nan | YES |  |
| ADJUSTED_CLOSE_PRICE | FLOAT | nan | nan | nan | YES |  |
| COMPANY_SK | NUMBER | nan | 38.0 | 0.0 | YES |  |
| COMPANY_NAME | TEXT | 200.0 | nan | nan | YES |  |
| ISIN | TEXT | 12.0 | nan | nan | YES |  |
| NSE_INDUSTRY | TEXT | 100.0 | nan | nan | YES |  |
| SECTOR_CODE | TEXT | 30.0 | nan | nan | YES |  |
| SECTOR_NAME | TEXT | 100.0 | nan | nan | YES |  |
| IS_INDEX_MEMBER | BOOLEAN | nan | nan | nan | YES |  |
| LAST_BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| IS_DELETED | BOOLEAN | nan | nan | nan | NO |  |

## RAW.COMPANY_LANDING

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| SNAPSHOT_DATE | TEXT | 30.0 | nan | nan | YES |  |
| SNAPSHOT_TYPE | TEXT | 50.0 | nan | nan | YES |  |
| SYMBOL | TEXT | 50.0 | nan | nan | YES |  |
| COMPANY_NAME | TEXT | 300.0 | nan | nan | YES |  |
| NSE_INDUSTRY | TEXT | 200.0 | nan | nan | YES |  |
| SECTOR_CODE | TEXT | 100.0 | nan | nan | YES |  |
| ISIN | TEXT | 50.0 | nan | nan | YES |  |
| IS_INDEX_MEMBER | TEXT | 20.0 | nan | nan | YES |  |
| SOURCE_SYSTEM | TEXT | 100.0 | nan | nan | YES |  |
| SOURCE_FILE | TEXT | 500.0 | nan | nan | YES |  |
| FILE_ROW_NUMBER | NUMBER | nan | 18.0 | 0.0 | YES |  |
| LOADED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## RAW.EOD_LANDING

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| TRADE_DATE | TEXT | 30.0 | nan | nan | YES |  |
| SYMBOL | TEXT | 50.0 | nan | nan | YES |  |
| SERIES | TEXT | 20.0 | nan | nan | YES |  |
| PREV_CLOSE | TEXT | 50.0 | nan | nan | YES |  |
| OPEN_PRICE | TEXT | 50.0 | nan | nan | YES |  |
| HIGH_PRICE | TEXT | 50.0 | nan | nan | YES |  |
| LOW_PRICE | TEXT | 50.0 | nan | nan | YES |  |
| LAST_PRICE | TEXT | 50.0 | nan | nan | YES |  |
| CLOSE_PRICE | TEXT | 50.0 | nan | nan | YES |  |
| VWAP | TEXT | 50.0 | nan | nan | YES |  |
| VOLUME | TEXT | 50.0 | nan | nan | YES |  |
| TURNOVER_INR | TEXT | 50.0 | nan | nan | YES |  |
| TRADES | TEXT | 50.0 | nan | nan | YES |  |
| DELIVERABLE_VOLUME | TEXT | 50.0 | nan | nan | YES |  |
| DELIVERABLE_PCT | TEXT | 50.0 | nan | nan | YES |  |
| RECORD_ACTION | TEXT | 20.0 | nan | nan | YES |  |
| SOURCE_SYSTEM | TEXT | 100.0 | nan | nan | YES |  |
| SOURCE_FILE | TEXT | 500.0 | nan | nan | YES |  |
| FILE_ROW_NUMBER | NUMBER | nan | 18.0 | 0.0 | YES |  |
| LOADED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## STRATEGY.DIM_SECTOR_STRATEGY

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| STRATEGY_ID | TEXT | 30.0 | nan | nan | NO |  |
| STRATEGY_NAME | TEXT | 100.0 | nan | nan | NO |  |
| DESCRIPTION | TEXT | 500.0 | nan | nan | YES |  |
| REBALANCE_FREQUENCY | TEXT | 20.0 | nan | nan | NO |  |
| DRIFT_THRESHOLD | FLOAT | nan | nan | nan | NO |  |
| TRANSACTION_COST_BPS | FLOAT | nan | nan | nan | NO |  |
| INITIAL_CAPITAL | FLOAT | nan | nan | nan | NO |  |
| START_DATE | DATE | nan | nan | nan | NO |  |
| IS_ACTIVE | BOOLEAN | nan | nan | nan | NO |  |
| UPDATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |

## STRATEGY.DIM_STRATEGY

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| STRATEGY_ID | NUMBER | nan | 10.0 | 0.0 | NO |  |
| STRATEGY_CODE | TEXT | 50.0 | nan | nan | NO |  |
| STRATEGY_NAME | TEXT | 200.0 | nan | nan | NO |  |
| STRATEGY_DESCRIPTION | TEXT | 1000.0 | nan | nan | YES |  |
| STRATEGY_TYPE | TEXT | 50.0 | nan | nan | YES |  |
| BENCHMARK_SYMBOL | TEXT | 50.0 | nan | nan | YES |  |
| INITIAL_CAPITAL | NUMBER | nan | 20.0 | 2.0 | YES |  |
| IS_ACTIVE | BOOLEAN | nan | nan | nan | YES | TRUE |
| EFFECTIVE_FROM | DATE | nan | nan | nan | YES |  |
| EFFECTIVE_TO | DATE | nan | nan | nan | YES |  |
| CREATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |
| UPDATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## STRATEGY.FACT_PORTFOLIO_DAILY

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| STRATEGY_ID | TEXT | 30.0 | nan | nan | NO |  |
| TRADE_DATE | DATE | nan | nan | nan | NO |  |
| PORTFOLIO_VALUE | FLOAT | nan | nan | nan | YES |  |
| DAILY_RETURN | FLOAT | nan | nan | nan | YES |  |
| BUY_HOLD_VALUE | FLOAT | nan | nan | nan | YES |  |
| BUY_HOLD_RETURN | FLOAT | nan | nan | nan | YES |  |
| TRANSACTION_COST | FLOAT | nan | nan | nan | YES |  |
| IS_REVIEW_DAY | BOOLEAN | nan | nan | nan | YES |  |
| IS_REBALANCE_DAY | BOOLEAN | nan | nan | nan | YES |  |
| RUN_ID | TEXT | 60.0 | nan | nan | YES |  |
| REFRESHED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |

## STRATEGY.FACT_PORTFOLIO_HOLDING_DAILY

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| STRATEGY_ID | TEXT | 30.0 | nan | nan | NO |  |
| TRADE_DATE | DATE | nan | nan | nan | NO |  |
| SECTOR_CODE | TEXT | 30.0 | nan | nan | NO |  |
| SLEEVE_VALUE | FLOAT | nan | nan | nan | YES |  |
| ACTUAL_WEIGHT | FLOAT | nan | nan | nan | YES |  |
| TARGET_WEIGHT | FLOAT | nan | nan | nan | YES |  |
| DRIFT | FLOAT | nan | nan | nan | YES |  |
| RUN_ID | TEXT | 60.0 | nan | nan | YES |  |

## STRATEGY.FACT_REBALANCE_EVENT

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| STRATEGY_ID | TEXT | 30.0 | nan | nan | NO |  |
| REVIEW_DATE | DATE | nan | nan | nan | NO |  |
| SECTOR_CODE | TEXT | 30.0 | nan | nan | NO |  |
| WEIGHT_BEFORE | FLOAT | nan | nan | nan | YES |  |
| TARGET_WEIGHT | FLOAT | nan | nan | nan | YES |  |
| WEIGHT_DIFFERENCE | FLOAT | nan | nan | nan | YES |  |
| MAX_ABS_DRIFT | FLOAT | nan | nan | nan | YES |  |
| REBALANCE_ACTION | TEXT | 30.0 | nan | nan | YES |  |
| TRADE_VALUE | FLOAT | nan | nan | nan | YES |  |
| TRANSACTION_COST | FLOAT | nan | nan | nan | YES |  |
| IS_EXECUTED | BOOLEAN | nan | nan | nan | YES |  |
| RUN_ID | TEXT | 60.0 | nan | nan | YES |  |

## STRATEGY.SECTOR_TARGET_ALLOCATION

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| STRATEGY_ID | TEXT | 30.0 | nan | nan | NO |  |
| SECTOR_CODE | TEXT | 30.0 | nan | nan | NO |  |
| TARGET_WEIGHT | FLOAT | nan | nan | nan | NO |  |
| EFFECTIVE_FROM | DATE | nan | nan | nan | NO |  |
| UPDATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |

## STRATEGY.STG_PORTFOLIO_DAILY

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| STRATEGY_ID | TEXT | 30.0 | nan | nan | YES |  |
| TRADE_DATE | DATE | nan | nan | nan | YES |  |
| PORTFOLIO_VALUE | FLOAT | nan | nan | nan | YES |  |
| DAILY_RETURN | FLOAT | nan | nan | nan | YES |  |
| BUY_HOLD_VALUE | FLOAT | nan | nan | nan | YES |  |
| BUY_HOLD_RETURN | FLOAT | nan | nan | nan | YES |  |
| TRANSACTION_COST | FLOAT | nan | nan | nan | YES |  |
| IS_REVIEW_DAY | BOOLEAN | nan | nan | nan | YES |  |
| IS_REBALANCE_DAY | BOOLEAN | nan | nan | nan | YES |  |

## STRATEGY.STG_PORTFOLIO_HOLDING_DAILY

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| STRATEGY_ID | TEXT | 30.0 | nan | nan | YES |  |
| TRADE_DATE | DATE | nan | nan | nan | YES |  |
| SECTOR_CODE | TEXT | 30.0 | nan | nan | YES |  |
| SLEEVE_VALUE | FLOAT | nan | nan | nan | YES |  |
| ACTUAL_WEIGHT | FLOAT | nan | nan | nan | YES |  |
| TARGET_WEIGHT | FLOAT | nan | nan | nan | YES |  |
| DRIFT | FLOAT | nan | nan | nan | YES |  |

## STRATEGY.STG_REBALANCE_EVENT

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| STRATEGY_ID | TEXT | 30.0 | nan | nan | YES |  |
| REVIEW_DATE | DATE | nan | nan | nan | YES |  |
| SECTOR_CODE | TEXT | 30.0 | nan | nan | YES |  |
| WEIGHT_BEFORE | FLOAT | nan | nan | nan | YES |  |
| TARGET_WEIGHT | FLOAT | nan | nan | nan | YES |  |
| WEIGHT_DIFFERENCE | FLOAT | nan | nan | nan | YES |  |
| MAX_ABS_DRIFT | FLOAT | nan | nan | nan | YES |  |
| REBALANCE_ACTION | TEXT | 30.0 | nan | nan | YES |  |
| TRADE_VALUE | FLOAT | nan | nan | nan | YES |  |
| TRANSACTION_COST | FLOAT | nan | nan | nan | YES |  |
| IS_EXECUTED | BOOLEAN | nan | nan | nan | YES |  |

## STRATEGY.STRATEGY_SCORECARD

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| STRATEGY_ID | TEXT | 30.0 | nan | nan | NO |  |
| STRATEGY_NAME | TEXT | 100.0 | nan | nan | YES |  |
| START_DATE | DATE | nan | nan | nan | YES |  |
| END_DATE | DATE | nan | nan | nan | YES |  |
| ENDING_VALUE | FLOAT | nan | nan | nan | YES |  |
| BUY_HOLD_ENDING_VALUE | FLOAT | nan | nan | nan | YES |  |
| CAGR_PCT | FLOAT | nan | nan | nan | YES |  |
| BUY_HOLD_CAGR_PCT | FLOAT | nan | nan | nan | YES |  |
| VOLATILITY_PCT | FLOAT | nan | nan | nan | YES |  |
| BUY_HOLD_VOLATILITY_PCT | FLOAT | nan | nan | nan | YES |  |
| SHARPE_RATIO | FLOAT | nan | nan | nan | YES |  |
| BUY_HOLD_SHARPE_RATIO | FLOAT | nan | nan | nan | YES |  |
| MAX_DRAWDOWN_PCT | FLOAT | nan | nan | nan | YES |  |
| BUY_HOLD_MAX_DRAWDOWN_PCT | FLOAT | nan | nan | nan | YES |  |
| REVIEWS_HELD | NUMBER | nan | 6.0 | 0.0 | YES |  |
| REBALANCES_EXECUTED | NUMBER | nan | 6.0 | 0.0 | YES |  |
| TOTAL_TRANSACTION_COST | FLOAT | nan | nan | nan | YES |  |
| REFRESHED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |

## STRATEGY.STRATEGY_TARGET_ALLOCATION

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| STRATEGY_ID | NUMBER | nan | 10.0 | 0.0 | NO |  |
| SYMBOL | TEXT | 50.0 | nan | nan | NO |  |
| TARGET_WEIGHT | NUMBER | nan | 12.0 | 6.0 | NO |  |
| MIN_WEIGHT | NUMBER | nan | 12.0 | 6.0 | YES |  |
| MAX_WEIGHT | NUMBER | nan | 12.0 | 6.0 | YES |  |
| EFFECTIVE_FROM | DATE | nan | nan | nan | NO |  |
| EFFECTIVE_TO | DATE | nan | nan | nan | YES |  |
| CREATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |
| UPDATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## STRATEGY.V_CURRENT_REBALANCE_SIGNAL

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| STRATEGY_ID | NUMBER | nan | 10.0 | 0.0 | NO |  |
| STRATEGY_CODE | TEXT | 50.0 | nan | nan | YES |  |
| STRATEGY_NAME | TEXT | 200.0 | nan | nan | YES |  |
| TRADE_DATE | DATE | nan | nan | nan | NO |  |
| SYMBOL | TEXT | 50.0 | nan | nan | NO |  |
| QUANTITY | NUMBER | nan | 20.0 | 6.0 | YES |  |
| PRICE | NUMBER | nan | 20.0 | 4.0 | YES |  |
| MARKET_VALUE | NUMBER | nan | 20.0 | 4.0 | YES |  |
| PORTFOLIO_WEIGHT | NUMBER | nan | 12.0 | 6.0 | YES |  |
| TARGET_WEIGHT | NUMBER | nan | 12.0 | 6.0 | YES |  |
| WEIGHT_DRIFT | NUMBER | nan | 12.0 | 6.0 | YES |  |
| WEIGHT_DIFFERENCE | NUMBER | nan | 13.0 | 6.0 | YES |  |
| REBALANCE_SIGNAL | TEXT | 14.0 | nan | nan | YES |  |
| BATCH_ID | TEXT | 100.0 | nan | nan | YES |  |

## UTIL.BACKUP_INCREMENTAL_TEST_FACT

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| TRADE_DATE | DATE | nan | nan | nan | YES |  |
| DATE_KEY | NUMBER | nan | 8.0 | 0.0 | YES |  |
| SYMBOL | TEXT | 30.0 | nan | nan | YES |  |
| SERIES | TEXT | 5.0 | nan | nan | YES |  |
| PREV_CLOSE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| OPEN_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| HIGH_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| LOW_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| LAST_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| CLOSE_PRICE | NUMBER | nan | 18.0 | 4.0 | YES |  |
| VWAP | NUMBER | nan | 18.0 | 4.0 | YES |  |
| VOLUME | NUMBER | nan | 38.0 | 0.0 | YES |  |
| TURNOVER_INR | NUMBER | nan | 38.0 | 2.0 | YES |  |
| TRADES | NUMBER | nan | 38.0 | 0.0 | YES |  |
| DELIVERABLE_VOLUME | NUMBER | nan | 38.0 | 0.0 | YES |  |
| DELIVERABLE_PCT | NUMBER | nan | 9.0 | 4.0 | YES |  |
| DAILY_RETURN | FLOAT | nan | nan | nan | YES |  |
| RETURN_QUALITY | TEXT | 10.0 | nan | nan | YES |  |
| IS_DELETED | BOOLEAN | nan | nan | nan | YES |  |
| ROW_HASH | TEXT | 64.0 | nan | nan | YES |  |
| SOURCE_SYSTEM | TEXT | 50.0 | nan | nan | YES |  |
| SOURCE_FILE | TEXT | 500.0 | nan | nan | YES |  |
| FIRST_BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| LAST_BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| INSERTED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |
| UPDATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |

## UTIL.BATCH_AUDIT

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| BATCH_ID | TEXT | 100.0 | nan | nan | NO |  |
| PIPELINE_NAME | TEXT | 200.0 | nan | nan | YES |  |
| BATCH_STATUS | TEXT | 30.0 | nan | nan | YES |  |
| START_TIME | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |
| END_TIME | TIMESTAMP_NTZ | nan | nan | nan | YES |  |
| ROWS_PROCESSED | NUMBER | nan | 38.0 | 0.0 | YES |  |
| ERROR_MESSAGE | TEXT | 5000.0 | nan | nan | YES |  |
| CREATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |
| RUN_ID | TEXT | 60.0 | nan | nan | YES |  |
| BATCH_TYPE | TEXT | 30.0 | nan | nan | YES |  |
| FILE_COUNT | NUMBER | nan | 38.0 | 0.0 | YES |  |
| ROWS_LOADED | NUMBER | nan | 38.0 | 0.0 | YES |  |
| ROWS_REJECTED | NUMBER | nan | 38.0 | 0.0 | YES |  |
| ROWS_INSERTED | NUMBER | nan | 38.0 | 0.0 | YES |  |
| ROWS_UPDATED | NUMBER | nan | 38.0 | 0.0 | YES |  |
| ROWS_DELETED | NUMBER | nan | 38.0 | 0.0 | YES |  |
| ROWS_UNCHANGED | NUMBER | nan | 38.0 | 0.0 | YES |  |

## UTIL.CDC_CHANGE_LOG

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| CHANGE_ID | NUMBER | nan | 38.0 | 0.0 | YES |  |
| BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| TABLE_NAME | TEXT | 100.0 | nan | nan | NO |  |
| BUSINESS_KEY | TEXT | 200.0 | nan | nan | NO |  |
| CHANGE_TYPE | TEXT | 30.0 | nan | nan | NO |  |
| OLD_HASH | TEXT | 64.0 | nan | nan | YES |  |
| NEW_HASH | TEXT | 64.0 | nan | nan | YES |  |
| CHANGE_DETAILS | VARIANT | nan | nan | nan | YES |  |
| CHANGED_AT | TIMESTAMP_NTZ | nan | nan | nan | NO |  |

## UTIL.DQ_REJECTED_ROWS

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| SOURCE_TABLE | TEXT | 100.0 | nan | nan | NO |  |
| SOURCE_FILE | TEXT | 500.0 | nan | nan | YES |  |
| FILE_ROW_NUMBER | NUMBER | nan | 18.0 | 0.0 | YES |  |
| REJECT_REASON | TEXT | 500.0 | nan | nan | NO |  |
| RECORD | VARIANT | nan | nan | nan | YES |  |
| REJECTED_AT | TIMESTAMP_NTZ | nan | nan | nan | NO |  |

## UTIL.DQ_RESULTS

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| DQ_RESULT_ID | NUMBER | nan | 38.0 | 0.0 | YES |  |
| BATCH_ID | TEXT | 100.0 | nan | nan | YES |  |
| CHECK_NAME | TEXT | 200.0 | nan | nan | YES |  |
| CHECK_STATUS | TEXT | 30.0 | nan | nan | YES |  |
| CHECK_MESSAGE | TEXT | 5000.0 | nan | nan | YES |  |
| CHECKED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |

## UTIL.FILE_MANIFEST

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| FILE_ID | NUMBER | nan | 38.0 | 0.0 | YES |  |
| FILE_NAME | TEXT | 500.0 | nan | nan | YES |  |
| FILE_PATH | TEXT | 1000.0 | nan | nan | YES |  |
| FILE_STATUS | TEXT | 30.0 | nan | nan | YES |  |
| ROWS_LOADED | NUMBER | nan | 38.0 | 0.0 | YES |  |
| LOAD_TIME | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |
| ERROR_MESSAGE | TEXT | 5000.0 | nan | nan | YES |  |
| FILE_MD5 | TEXT | 32.0 | nan | nan | YES |  |
| STAGE_PATH | TEXT | 500.0 | nan | nan | YES |  |
| FILE_TYPE | TEXT | 20.0 | nan | nan | YES |  |
| SOURCE_SYSTEM | TEXT | 50.0 | nan | nan | YES |  |
| FILE_SIZE_BYTES | NUMBER | nan | 18.0 | 0.0 | YES |  |
| ROW_COUNT | NUMBER | nan | 18.0 | 0.0 | YES |  |
| MIN_BUSINESS_DATE | DATE | nan | nan | nan | YES |  |
| MAX_BUSINESS_DATE | DATE | nan | nan | nan | YES |  |
| BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| REGISTERED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |
| LOADED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |

## UTIL.LOAD_WATERMARK

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| PIPELINE_NAME | TEXT | 100.0 | nan | nan | NO |  |
| WATERMARK_DATE | DATE | nan | nan | nan | YES |  |
| LAST_SUCCESSFUL_BATCH_ID | TEXT | 60.0 | nan | nan | YES |  |
| LAST_RUN_ID | TEXT | 60.0 | nan | nan | YES |  |
| UPDATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES |  |

## UTIL.PIPELINE_RUN

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| RUN_ID | TEXT | 100.0 | nan | nan | NO |  |
| PIPELINE_NAME | TEXT | 200.0 | nan | nan | YES |  |
| START_TIME | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |
| END_TIME | TIMESTAMP_NTZ | nan | nan | nan | YES |  |
| RUN_STATUS | TEXT | 30.0 | nan | nan | YES |  |
| ERROR_MESSAGE | TEXT | 5000.0 | nan | nan | YES |  |
| CREATED_AT | TIMESTAMP_NTZ | nan | nan | nan | YES | CURRENT_TIMESTAMP() |
| ENVIRONMENT | TEXT | 30.0 | nan | nan | YES |  |
| TRIGGERED_BY | TEXT | 100.0 | nan | nan | YES |  |
| CODE_VERSION | TEXT | 50.0 | nan | nan | YES |  |
| GIT_COMMIT | TEXT | 100.0 | nan | nan | YES |  |

## UTIL.STEP_AUDIT

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| RUN_ID | TEXT | 60.0 | nan | nan | NO |  |
| STEP_NAME | TEXT | 100.0 | nan | nan | NO |  |
| ATTEMPT | NUMBER | nan | 3.0 | 0.0 | NO |  |
| STEP_STATUS | TEXT | 20.0 | nan | nan | NO |  |
| START_TIME | TIMESTAMP_NTZ | nan | nan | nan | YES |  |
| END_TIME | TIMESTAMP_NTZ | nan | nan | nan | YES |  |
| MESSAGE | TEXT | 5000.0 | nan | nan | YES |  |

## UTIL.V_PIPELINE_HEALTH

| Column | Data Type | Length | Precision | Scale | Nullable | Default |
|---|---|---|---|---|---|---|
| REPORT_GENERATED_AT | TIMESTAMP_LTZ | nan | nan | nan | YES |  |
| TOTAL_PIPELINE_RUNS | NUMBER | nan | 18.0 | 0.0 | YES |  |
| SUCCESSFUL_PIPELINE_RUNS | NUMBER | nan | 13.0 | 0.0 | YES |  |
| FAILED_PIPELINE_RUNS | NUMBER | nan | 13.0 | 0.0 | YES |  |
| LATEST_PIPELINE_STATUS | TEXT | 30.0 | nan | nan | YES |  |
| LATEST_PIPELINE_START_TIME | TIMESTAMP_NTZ | nan | nan | nan | YES |  |
| TOTAL_BATCHES | NUMBER | nan | 18.0 | 0.0 | YES |  |
| FAILED_BATCHES | NUMBER | nan | 13.0 | 0.0 | YES |  |
| TOTAL_DQ_CHECKS | NUMBER | nan | 18.0 | 0.0 | YES |  |
| FAILED_DQ_CHECKS | NUMBER | nan | 13.0 | 0.0 | YES |  |
| TOTAL_FILES | NUMBER | nan | 18.0 | 0.0 | YES |  |
| FAILED_FILES | NUMBER | nan | 13.0 | 0.0 | YES |  |
| LATEST_STOCK_TRADE_DATE | DATE | nan | nan | nan | YES |  |

## Declared Constraints

| Schema | Table | Constraint | Type | Enforced |
|---|---|---|---|---|
| ANALYTICS | COMPANY_PERFORMANCE | PK_COMPANY_PERFORMANCE | PRIMARY KEY | NO |
| ANALYTICS | SECTOR_ANNUAL_PERFORMANCE | PK_SECTOR_ANNUAL_PERFORMANCE | PRIMARY KEY | NO |
| ANALYTICS | SECTOR_DAILY_PERFORMANCE | PK_SECTOR_DAILY_PERFORMANCE | PRIMARY KEY | NO |
| ANALYTICS | SECTOR_ERA_PERFORMANCE | PK_SECTOR_ERA_PERFORMANCE | PRIMARY KEY | NO |
| ANALYTICS | SECTOR_SCORECARD | PK_SECTOR_SCORECARD | PRIMARY KEY | NO |
| CLEAN | DIM_COMPANY | UK_DIM_COMPANY_VERSION | UNIQUE | NO |
| CLEAN | DIM_COMPANY | PK_DIM_COMPANY | PRIMARY KEY | NO |
| CLEAN | DIM_COMPANY | FK_DIM_COMPANY_SECTOR | FOREIGN KEY | NO |
| CLEAN | DIM_DATE | PK_DIM_DATE | PRIMARY KEY | NO |
| CLEAN | DIM_MARKET_ERA | PK_DIM_MARKET_ERA | PRIMARY KEY | NO |
| CLEAN | DIM_SECTOR | PK_DIM_SECTOR | PRIMARY KEY | NO |
| CLEAN | FACT_SECTOR_DAILY | PK_FACT_SECTOR_DAILY | PRIMARY KEY | NO |
| CLEAN | FACT_SECTOR_DAILY | FK_FACT_SECTOR_DAILY_DATE | FOREIGN KEY | NO |
| CLEAN | FACT_STOCK_DAILY | FK_FACT_STOCK_DAILY_DATE | FOREIGN KEY | NO |
| CLEAN | FACT_STOCK_DAILY | PK_FACT_STOCK_DAILY | PRIMARY KEY | NO |
| CLEAN | INDUSTRY_SECTOR_MAP | PK_INDUSTRY_SECTOR_MAP | PRIMARY KEY | NO |
| CLEAN | SYMBOL_ALIAS | PK_SYMBOL_ALIAS | PRIMARY KEY | NO |
| STRATEGY | DIM_SECTOR_STRATEGY | PK_DIM_SECTOR_STRATEGY | PRIMARY KEY | NO |
| STRATEGY | DIM_STRATEGY | PK_DIM_STRATEGY | PRIMARY KEY | NO |
| STRATEGY | FACT_PORTFOLIO_DAILY | SYS_CONSTRAINT_b81c0f78-5024-4ad5-a0f5-fd1ea627a9be | PRIMARY KEY | NO |
| STRATEGY | FACT_PORTFOLIO_HOLDING_DAILY | SYS_CONSTRAINT_9721ba86-3bd8-4dca-9884-e8d77150a556 | PRIMARY KEY | NO |
| STRATEGY | FACT_REBALANCE_EVENT | SYS_CONSTRAINT_c69bbb25-8b87-463a-81d5-1a10a48e0a89 | PRIMARY KEY | NO |
| STRATEGY | SECTOR_TARGET_ALLOCATION | PK_SECTOR_TARGET_ALLOCATION | PRIMARY KEY | NO |
| STRATEGY | STRATEGY_SCORECARD | SYS_CONSTRAINT_d42b6a11-8df3-4abd-93ba-32e895b948bb | PRIMARY KEY | NO |
| STRATEGY | STRATEGY_TARGET_ALLOCATION | PK_STRATEGY_TARGET_ALLOCATION | PRIMARY KEY | NO |
| UTIL | LOAD_WATERMARK | PK_LOAD_WATERMARK | PRIMARY KEY | NO |