# Data flow and analytical assumptions

CSV → UTIL.N50_INPUT → BRONZE raw tables → SILVER checked batch rows → GOLD current facts, company versions and reporting views. AUDIT receives events independently. UTIL controls the handoff. Snowpark sends SQL operations to Snowflake and collects only sector aggregates for simulation.

| Object | Grain / relationship |
|---|---|
| BRONZE.PRICES_RAW and COMPANIES_RAW | One record per batch, source filename and file row. No business changes. |
| SILVER.PRICE_BATCH | One accepted trading date, canonical symbol and EQ series per batch |
| SILVER.COMPANY_BATCH | Unique ISIN and canonical symbol per batch |
| GOLD.DIM_COMPANY | One observed version of an ISIN, identified by company_sk |
| GOLD.FACT_STOCK_DAILY | One ISIN, trading date and series, with source batch and row |
| GOLD.DIM_DATE / DIM_MARKET_ERA | Observed trading date and calendar decade |
| GOLD.FACT_SECTOR_DAILY | Trade date and original industry label |
| GOLD.PORTFOLIO_DAILY | Latest simulation, one strategy and day, with allocation object |

The sixteen alias mappings come from matching each company's history to metadata. The 50 individual files overlap the combined file. Never load them together. Industry is the sector proxy, with 13 labels. For the available source, industry-to-sector mapping is one to one. This explains why sector counts can differ from Praveen's separate seed taxonomy.

Gold compares typed measures with null-safe IS DISTINCT FROM, then uses MERGE. Unchanged observations keep original lineage. Company name changes overwrite the current version (SCD1). Sector, symbol or series changes close the old version and add a new one (SCD2). Combined changes use SCD2. Validity is a half-open UTC observation interval. No business deletes are inferred from omissions. Snapshot coverage is the operator's responsibility. The single source snapshot cannot reconstruct earlier membership. Reporting deliberately joins current classification by ISIN. The example also illustrates why a historical sector study needs dated metadata.

Prices are unadjusted. Returns use prior observed close. Monthly and yearly figures compound available returns. Rolling indicators use up to 20, 50 or 200 observations. Volatility is daily sample standard deviation. The illustrative rolling Sharpe uses zero risk-free rate and 252 sessions. Sector contribution divides individual return by available return count. Corporate actions and survivor bias limit interpretation.

## Portfolio

CORE4_EQUAL uses IT, PHARMA, FINANCIAL SERVICES and ENERGY. IT_HC_5050 uses IT and PHARMA as the healthcare proxy. Four-sector membership and numeric settings are assumptions. Start at 100000 units on the first date with all requested sector returns. Allocate equally. After that, missing sector returns are treated as zero. Review after the first observed close of each new month or quarter. At absolute drift of at least five percentage points, calculate 10 bps on gross absolute trade value and distribute net NAV equally. HOLD_NAV tracks initial sector sleeves without cross-sector rebalancing. Each underlying sector return is an equal-weight daily average. Historical simulation only.

Change GOLD.DIM_STRATEGY settings consistently across each basket. Allowed frequencies MONTHLY and QUARTERLY. Next successful new batch recomputes the simulation. Only the latest simulation is published. Prior run totals remain in audit. Holdings are sector weights, not share quantities.
