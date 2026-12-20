# NIFTY50 Analytics – Portfolio Strategy and Rebalancing

## 1. Objective

The strategy engine evaluates historical sector-based investment strategies using daily sector returns, target allocations, portfolio drift and transaction costs.

The objective is to compare periodically rebalanced portfolios against buy-and-hold portfolios.

The engine is designed for historical analytical simulation, not live investment execution.

## 2. Strategy Architecture

```mermaid
flowchart TD
    A[FACT_SECTOR_DAILY] --> D[Python Strategy Engine]
    B[DIM_SECTOR_STRATEGY] --> D
    C[SECTOR_TARGET_ALLOCATION] --> D
    D --> E[Calculate Daily Returns]
    E --> F[Calculate Portfolio Weights]
    F --> G{Scheduled Review Day}
    G -->|No| J[Maintain Holdings]
    G -->|Yes| H{Drift Threshold Reached}
    H -->|No| J
    H -->|Yes| I[Rebalance and Deduct Costs]
    I --> K[Strategy Staging Tables]
    J --> K
    K --> L[Publish Strategy Facts]
    L --> M[Strategy Scorecard]
    M --> N[Power BI Reporting]
```

## 3. Active Strategies

| Strategy ID | Description |
|---|---|
| CORE4_EQUAL | Equal allocation across four configured sectors |
| IT_HC_5050 | Equal allocation between IT and Healthcare |

CORE4_EQUAL assigns a target weight of 25 percent to each configured sector.

IT_HC_5050 assigns 50 percent to IT and 50 percent to Healthcare.

Strategy parameters are maintained in Snowflake configuration tables rather than hardcoded into the simulation engine.

## 4. Strategy Configuration

Physical table:

STRATEGY.DIM_SECTOR_STRATEGY

| Column | Description |
|---|---|
| STRATEGY_ID | Unique strategy identifier |
| STRATEGY_NAME | Strategy name |
| DESCRIPTION | Strategy explanation |
| REBALANCE_FREQUENCY | Review frequency |
| DRIFT_THRESHOLD | Minimum allocation deviation |
| TRANSACTION_COST_BPS | Trading cost in basis points |
| INITIAL_CAPITAL | Starting portfolio capital |
| START_DATE | Simulation start date |
| IS_ACTIVE | Active strategy indicator |
| UPDATED_AT | Configuration update timestamp |

## 5. Target Allocation

Physical table:

STRATEGY.SECTOR_TARGET_ALLOCATION

| Column | Description |
|---|---|
| STRATEGY_ID | Strategy identifier |
| SECTOR_CODE | Target sector |
| TARGET_WEIGHT | Desired allocation |
| EFFECTIVE_FROM | Allocation effective date |
| UPDATED_AT | Configuration update timestamp |

Target allocations are effective-dated.

The simulation selects the latest applicable allocation configuration for each trading date.

Validation rules:

- Target weights must be nonnegative.
- Target weights must total 100 percent.
- Target sectors must exist in the sector return dataset.
- Initial capital must be positive.
- Drift threshold must be between zero and one.
- Transaction cost must be within the supported range.

## 6. Strategy Input

The primary input table is:

CLEAN.FACT_SECTOR_DAILY

Required attributes:

- TRADE_DATE
- SECTOR_CODE
- SECTOR_EW_RETURN

The Python engine transforms sector observations into a date-by-sector return matrix.

Each row represents a trading date.

Each column represents a sector.

## 7. Sector Return Calculation

Sector daily return is calculated using the equal-weighted average of eligible company daily returns.

Sector Return = Sum of Eligible Stock Returns / Number of Eligible Stocks

The calculation excludes deleted records, invalid returns and flagged suspect returns.

Historical company membership is reconstructed from available seed data.

The resulting sector return series is a reconstructed analytical basket rather than an official historical Nifty50 sector index.

## 8. Portfolio Initialization

The engine determines the earliest eligible trading date based on:

- Configured strategy start date.
- Available target allocation effective dates.
- Availability of required sector return data.

Initial capital is allocated according to target weights.

Initial Sector Value = Initial Capital × Target Weight

The initial portfolio value is recorded without applying a first-day return.

## 9. Daily Portfolio Processing

For every subsequent trading date, each sector holding is updated using its daily return.

New Sector Value = Previous Sector Value × (1 + Sector Return)

Portfolio Value = Sum of All Sector Values

Portfolio Daily Return = Current Portfolio Value / Previous Portfolio Value - 1

The strategy engine records daily portfolio value, return, sector holdings and allocation weights.

Missing sector returns after initialization are currently treated as zero returns and counted for monitoring.

## 10. Portfolio Drift

Market movements cause actual portfolio weights to differ from target allocations.

Actual Weight = Sector Value / Total Portfolio Value

Weight Drift = Actual Weight - Target Weight

Maximum Absolute Drift = Maximum Absolute Sector Weight Deviation

Example:

| Sector | Target Weight | Actual Weight | Drift |
|---|---:|---:|---:|
| IT | 50% | 60% | +10 percentage points |
| Healthcare | 50% | 40% | -10 percentage points |

A positive drift represents an overweight allocation.

A negative drift represents an underweight allocation.

## 11. Rebalancing Strategy

Rebalancing restores the portfolio toward its configured target allocation.

The engine supports the following review frequencies:

| Frequency | Review Rule |
|---|---|
| DAILY | Every subsequent trading day |
| WEEKLY | First available trading day of each week |
| MONTHLY | First available trading day of each month |
| QUARTERLY | First available trading day of each quarter |
| ANNUAL | First available trading day of each year |

A review does not automatically trigger a trade.

Rebalancing is executed only when:

- The trading date is a scheduled review date.
- Maximum absolute allocation drift reaches or exceeds the configured threshold.
- The calculated trade amount is greater than zero.

## 12. Rebalance Trade Calculation

Target Sector Value = Portfolio Value Before Trading × Target Weight

Trade Value = Target Sector Value - Current Sector Value

| Trade Value | Action |
|---|---|
| Positive | BUY / INCREASE |
| Negative | SELL / REDUCE |
| Zero | HOLD |

The strategy engine records review events even when no trade is executed.

## 13. Transaction Cost

Transaction costs are calculated using the total absolute trade value.

Transaction Cost = Sum of Absolute Trade Values × Cost BPS / 10000

Example:

| Parameter | Value |
|---|---:|
| Portfolio value | 100000 |
| IT holding | 60000 |
| Healthcare holding | 40000 |
| Target allocation | 50:50 |
| IT sell value | 10000 |
| Healthcare buy value | 10000 |
| Total absolute traded value | 20000 |
| Example transaction cost | 10 BPS |
| Total transaction cost | 20 |
| Portfolio value after cost | 99980 |

After deducting transaction costs, the remaining portfolio value is distributed according to target weights.

The example cost is illustrative. Actual strategy costs are read from configuration.

## 14. Buy-and-Hold Benchmark

The engine maintains a separate buy-and-hold portfolio using the same initial capital and initial target allocation.

The buy-and-hold portfolio is not periodically rebalanced.

This enables comparison between:

- Rebalanced portfolio performance.
- Buy-and-hold portfolio performance.
- Transaction cost impact.
- Portfolio risk.
- Allocation drift.

The buy-and-hold comparison is a simulated strategy benchmark, not the official Nifty50 index return.

## 15. Strategy Output Tables

### Staging Tables

| Table | Purpose |
|---|---|
| STG_PORTFOLIO_DAILY | Daily portfolio simulation results |
| STG_PORTFOLIO_HOLDING_DAILY | Daily sector holdings |
| STG_REBALANCE_EVENT | Review and rebalancing events |

### Published Fact Tables

| Table | Grain |
|---|---|
| FACT_PORTFOLIO_DAILY | Strategy and trading date |
| FACT_PORTFOLIO_HOLDING_DAILY | Strategy, trading date and sector |
| FACT_REBALANCE_EVENT | Strategy, review date and sector |
| STRATEGY_SCORECARD | Strategy |

Published results include the pipeline RUN_ID where supported for execution traceability.

## 16. Performance Metrics

### Cumulative Return

Cumulative Return = Ending Value / Initial Value - 1

### Compound Annual Growth Rate

CAGR = (Ending Value / Initial Value) raised to the power of (365.25 / Elapsed Calendar Days) - 1

### Annualized Volatility

Annualized Volatility = Standard Deviation of Daily Returns × Square Root of 252

### Sharpe Ratio

Approximate Sharpe Ratio = (CAGR - Risk-Free Rate) / Annualized Volatility

The configured risk-free rate used in the current publishing calculation is 6 percent.

This is a CAGR-based approximation rather than the conventional arithmetic excess-return Sharpe ratio.

### Drawdown

Drawdown = Portfolio Value / Running Maximum Portfolio Value - 1

Maximum drawdown represents the largest observed decline from a previous portfolio peak.

### Additional Metrics

- Ending portfolio value.
- Buy-and-hold ending value.
- Total transaction costs.
- Number of reviews.
- Number of executed rebalances.
- Daily portfolio return.
- Actual allocation weight.
- Target allocation weight.
- Portfolio drift.

## 17. Python Implementation

The strategy engine is implemented using Python, Pandas and Snowpark.

Development notebook:

python/NIFTY50_STRATEGY_ENGINE.ipynb

Integrated orchestration notebook:

python/NIFTY50_BATCH_ORCHESTRATOR.ipynb

Scheduled execution notebook:

python/NIFTY50_DAILY_SCHEDULER.ipynb

The engine performs:

1. Read sector returns.
2. Read active strategy configurations.
3. Read effective-dated target allocations.
4. Validate configuration.
5. Construct sector return matrix.
6. Initialize portfolios.
7. Simulate daily returns.
8. Identify scheduled review dates.
9. Evaluate allocation drift.
10. Execute eligible rebalancing.
11. Calculate transaction costs.
12. Generate portfolio, holding and event records.
13. Validate results.
14. Write staging tables.
15. Publish strategy facts and scorecards.

## 18. Strategy Validation

The following validations are performed:

- Active strategy configurations exist.
- Required sectors are available.
- Target allocation weights total 100 percent.
- Daily actual portfolio weights total 100 percent.
- Portfolio business keys are unique.
- Holding business keys are unique.
- Returns are finite and greater than negative 100 percent.
- Published record counts match staging record counts.

## 19. Observed Execution Results

| Metric | Result |
|---|---:|
| Active strategies | 2 |
| Target allocation records | 6 |
| Sector return input records | 51403 |
| Daily portfolio records | 10612 |
| Daily holding records | 31836 |
| Rebalance event records | 850 |
| Strategy scorecard records | 2 |
| Invalid portfolio weights | 0 |

The 850 rebalance event records represent sector-level review and trade records, not 850 distinct executed portfolio rebalances.

The strategy engine completed successfully for both configured strategies.

## 20. Incremental Strategy Design

The current strategy engine performs full historical recomputation.

This approach was selected because portfolio values, transaction costs, drawdowns and allocation drift depend on previous trading dates.

A historical correction can affect every subsequent portfolio value.

### Future Incremental Approach

- Persist the latest portfolio state for each strategy.
- Persist sector holding values.
- Maintain strategy-specific processing watermarks.
- Identify the earliest affected trading date.
- Restore the latest valid portfolio checkpoint before that date.
- Recompute only the affected historical period.
- Publish corrected downstream strategy records.
- Advance the strategy watermark after successful publishing.

This checkpoint-based incremental strategy is a proposed enhancement and is not currently implemented.

## 21. Strategy Version Management

Strategy configurations are maintained separately from simulation code.

Effective-dated target allocations support historical configuration changes.

GitHub maintains the version history of SQL and Python implementation files.

Published portfolio records retain execution identifiers.

Future enhancements include immutable strategy configuration versions, Git commit identifiers and historical result snapshots for complete reproducibility.

## 22. Reporting Requirements

The Power BI dashboard will use strategy fact and scorecard tables to display:

- Portfolio value over time.
- Rebalanced versus buy-and-hold performance.
- Strategy CAGR comparison.
- Annualized volatility.
- Maximum drawdown.
- Transaction cost analysis.
- Actual versus target allocation.
- Rebalance event history.
- Sector allocation drift.

## 23. Limitations

- Historical membership is reconstructed from seed data.
- Historical constituent selection may introduce survivorship bias.
- Corporate action adjustments and merger continuity require additional validation.
- Missing sector returns are currently treated as zero.
- Transaction costs use a simplified proportional model.
- Taxes, slippage and market liquidity constraints are not modeled.
- Strategy processing currently uses full historical recomputation.
- The simulation does not execute real market orders.

## 24. Conclusion

The implemented strategy engine supports configurable sector allocation, historical portfolio simulation, periodic reviews, threshold-based rebalancing, transaction cost calculation and buy-and-hold comparison.

The architecture separates strategy configuration, simulation, validation and result publishing, allowing additional strategies to be introduced without redesigning the core data warehouse.