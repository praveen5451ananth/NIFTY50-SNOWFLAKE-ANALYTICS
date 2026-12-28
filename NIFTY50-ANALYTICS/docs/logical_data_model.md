# NIFTY50 Analytics – Logical Data Model

## 1. Objective

The logical data model represents the business entities and relationships required for historical stock analysis, sector performance measurement, portfolio simulation and strategy rebalancing.

The model supports analytical processing, incremental data ingestion, historical company attribute tracking and business intelligence reporting.

## 2. Business Entities

| Entity | Description | Business Identifier |
|---|---|---|
| Date | Calendar and trading date attributes | Date Key |
| Company | Company identity, industry and index membership | Symbol |
| Sector | Industry sector classification | Sector Code |
| Market Era | Historical market periods | Era ID |
| Stock Daily | Daily stock prices, volume and returns | Trade Date + Symbol |
| Sector Daily | Daily aggregated sector performance | Trade Date + Sector Code |
| Strategy | Portfolio investment configuration | Strategy ID |
| Target Allocation | Effective-dated sector allocation | Strategy ID + Sector + Effective Date |
| Portfolio Daily | Daily simulated portfolio performance | Strategy ID + Trade Date |
| Portfolio Holding | Daily sector-level portfolio allocation | Strategy ID + Trade Date + Sector |
| Rebalance Event | Scheduled review and allocation adjustment | Strategy ID + Review Date + Sector |

## 3. Entity Relationships

- One date can contain multiple stock observations.
- One company can contain multiple historical stock observations.
- One sector can contain multiple companies.
- One sector can contain multiple daily performance observations.
- One strategy can contain multiple target allocations.
- One strategy can contain multiple daily portfolio observations.
- One daily portfolio can contain multiple sector holdings.
- One strategy can contain multiple rebalancing events.
- Market eras classify observations using effective date ranges.

## 4. Historical Data Management

Company descriptive attribute corrections use SCD Type 1.

Changes in sector classification and index membership use SCD Type 2.

Historical company versions are identified using surrogate keys, effective dates, current flags and version numbers.

Historical stock symbols are standardized through the symbol alias mapping.

## 5. Business Rules

- Stock observations must be unique by trade date and symbol.
- Sector observations must be unique by trade date and sector.
- Portfolio weights must total 100 percent for each strategy and trading date.
- Strategy allocations must total 100 percent for each effective configuration.
- Rebalancing is determined by review frequency and allocation drift threshold.
- Transaction costs are included in simulated portfolio performance.
- Incremental changes are classified as insert, update, delete or unchanged.

## 6. Analytical Model

The warehouse uses a dimensional, star-style analytical model with multiple fact tables and shared business dimensions.

Stock-level facts support company analysis.

Sector-level facts support comparative sector performance.

Portfolio facts support strategy performance, allocation monitoring and rebalancing analysis.

## 7. Model Limitations

Historical index membership is reconstructed from seed data and does not represent independently verified historical Nifty50 constituents.

Historical symbol normalization is implemented through a view.

Strategy calculations currently recompute the complete historical portfolio.

The strategy model represents historical simulation rather than live trading.