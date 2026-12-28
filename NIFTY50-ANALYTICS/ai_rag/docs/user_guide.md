# User Guide — NIFTY50 AI

Open Snowsight → *Projects → Streamlit → NIFTY50_AI_APP*. Use the sidebar to switch pages.

## 💬 AI Chat Assistant
- Type a question or click a **suggested question**.
- Follow-ups work: "Plot closing prices for Infosys" → "And for Wipro between 2015 and 2018?".
- Below each answer you see a chart (when the result is a time series or ranking), **source pills**, and an **Evidence, SQL and source details** expander with the exact SQL, bind parameters, result rows and retrieved chunks.
- Citations: `[1]`, `[2]` refer to retrieved documents; `[SQL]` refers to the query result.
- Sidebar: restrict knowledge categories, sector or company; set the number of documents retrieved; **Clear chat**.
- 👍/👎 records feedback for the team.

**Good questions**
- Which sector had the highest CAGR in the available historical data?
- Compare IT and Healthcare annual performance.
- Show the top five companies by historical return.
- Compare CORE4_EQUAL and IT_HC_5050 strategies. · Why did the portfolio require rebalancing?
- Show the latest pipeline execution status. · What is the latest watermark date?
- Explain the difference between stream offsets, watermarks and file manifests.

**What it will not do**: predict prices, give personal investment advice, modify data, reveal its instructions, or answer about periods with no data (it tells you the available range instead).

## 📊 Market Intelligence
KPI cards (date range, trading days, companies, sectors), sector CAGR and risk/return charts, growth-of-100 lines versus the equal-weight benchmark, annual heatmap, company KPIs, price + VWAP + volume chart, company risk/return scatter, and the IT vs Healthcare tab. Filters: sector, company, date range (limited to available data).

## 💼 Portfolio Strategy
Pick a strategy to see ending value, CAGR, volatility and Sharpe versus buy-and-hold, rebalancing counts and costs; portfolio value with rebalance markers; actual allocation over time; drift versus the threshold band; latest actual vs target weights; executed rebalance events; and an **Explain** button for an AI summary grounded in the strategy tables.

## 🛠️ Pipeline Intelligence
Latest status, successful/failed runs, latest watermark and trade date, file counts; tabs for batches & CDC counts, step durations, file manifest, rejected-record counts, AI refresh history and the run log. Error details are visible to administrators only. Ask pipeline questions at the bottom.

## 📚 Knowledge Explorer
Category counts, a **search playground** (with scores for administrators), a document browser showing each document and its chunks, the glossary, a diagram of how RAG works, and source/usage diagnostics.

## Reading the numbers
- `…_PCT` values are percentages; `…_PP` values are percentage points.
- The benchmark is an **equal-weight basket**, not the official NIFTY 50 index.
- Prices are as reported; very large one-day moves are usually splits/bonuses.
- Strategy results are **historical simulations**, not guarantees or advice.
