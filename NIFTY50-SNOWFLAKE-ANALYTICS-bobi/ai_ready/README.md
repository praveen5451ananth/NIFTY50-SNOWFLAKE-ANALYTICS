# Data interface for a future AI assistant

Use a dedicated login with NIFTY50_AI_READER and no secondary privileges. Allow only parameterized queries on GOLD.AI_STOCK_HISTORY, GOLD.AI_SECTOR_HISTORY and GOLD.AI_PORTFOLIO. Limit dates and results. Expose the observed date range and current classification caveat when presenting historical results. No credentials, prompts or model calls are required by the SQL project.

Example for an authorized worksheet:

    SELECT trade_date, symbol, close_price, daily_return
    FROM NIFTY50_DB.GOLD.AI_STOCK_HISTORY
    WHERE symbol='TCS'
    ORDER BY trade_date DESC LIMIT 10;
