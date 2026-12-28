"""Streamlit in Snowflake. Deploy as analyst, never as an account administrator."""
import streamlit as st
from snowflake.snowpark.context import get_active_session
st.set_page_config(page_title="NIFTY50 | Research", layout="wide")
db=get_active_session()
def query(sql, *args):
    return db.sql(sql,params=list(args)).to_pandas()
st.title("NIFTY50 · Historical research")
st.caption("Unadjusted closing prices · current classification applied to history · simulated portfolios")
page=st.sidebar.radio("Explore",["Overview","Stock history","Sectors","Risk","Portfolio"])
stats=query("""SELECT COUNT(*) N,COUNT(DISTINCT ISIN) FIRMS,MIN(TRADE_DATE) FIRST_DAY,
MAX(TRADE_DATE) LAST_DAY FROM NIFTY50_DB.GOLD.STOCK_PERFORMANCE""").iloc[0]
if not stats.N:
    st.info("Load a batch before exploring results.")
    st.stop()
st.caption(f"{stats.FIRST_DAY} through {stats.LAST_DAY}")
if page=="Overview":
    a,b,c=st.columns(3)
    a.metric("Stock observations",f"{int(stats.N):,}")
    b.metric("Companies",int(stats.FIRMS))
    c.metric("Industries",len(query("SELECT * FROM NIFTY50_DB.GOLD.DIM_SECTOR")))
    st.subheader("Latest trading session")
    st.dataframe(query("""SELECT SYMBOL,INDUSTRY,CLOSE_PRICE,ROUND(100*DAILY_RETURN,2) RETURN_PCT,VOLUME
    FROM NIFTY50_DB.GOLD.STOCK_PERFORMANCE WHERE TRADE_DATE=? ORDER BY RETURN_PCT DESC NULLS LAST""",stats.LAST_DAY))
elif page in ["Risk","Stock history"]:
    ticker=st.selectbox("Stock",query("SELECT DISTINCT SYMBOL FROM NIFTY50_DB.GOLD.STOCK_PERFORMANCE ORDER BY SYMBOL").SYMBOL.tolist())
    df=query("""SELECT TRADE_DATE,CLOSE_PRICE,SMA20,SMA50,SMA200,100*DRAWDOWN DRAWDOWN_PCT,
     100*VOLATILITY20 VOLATILITY_PCT,SHARPE20_ZERO_RF FROM NIFTY50_DB.GOLD.FACT_STOCK_PERFORMANCE
     WHERE SYMBOL=? ORDER BY TRADE_DATE""",ticker).set_index("TRADE_DATE")
    if page=="Risk":
        st.metric("Maximum drawdown",f"{df.DRAWDOWN_PCT.min():.2f}%")
        st.line_chart(df[['DRAWDOWN_PCT','VOLATILITY_PCT']])
        st.caption("20-session sample volatility. Sharpe uses zero risk-free rate and 252 sessions.")
    else:st.line_chart(df[['CLOSE_PRICE','SMA20','SMA50','SMA200']])
    st.dataframe(df.tail(30))
elif page=="Sectors":
    df=query("""SELECT TRADE_DATE,INDUSTRY,100*SECTOR_RETURN RETURN_PCT FROM NIFTY50_DB.GOLD.FACT_SECTOR_DAILY
    WHERE TRADE_DATE>=DATEADD('day',-365,(SELECT MAX(TRADE_DATE) FROM NIFTY50_DB.GOLD.FACT_SECTOR_DAILY))""")
    names=sorted(df.INDUSTRY.unique())
    chosen=st.multiselect("Industries · daily returns (%)",names,default=names[:2])
    if chosen:st.line_chart(df.pivot(index='TRADE_DATE',columns='INDUSTRY',values='RETURN_PCT').sort_index()[chosen])
else:
    df=query("SELECT * FROM NIFTY50_DB.GOLD.PORTFOLIO_SUMMARY ORDER BY STRATEGY")
    if df.empty:
        st.info("No date covers all sectors in a configured basket.")
        st.stop()
    st.dataframe(df)
    name=st.selectbox("Strategy",df.STRATEGY.tolist())
    history=query("""SELECT TRADE_DATE,NAV,HOLD_NAV,FEE,REBALANCE FROM NIFTY50_DB.GOLD.FACT_PORTFOLIO_DAILY
     WHERE STRATEGY=? ORDER BY TRADE_DATE""",name).set_index('TRADE_DATE')
    st.line_chart(history[['NAV','HOLD_NAV']])
    st.subheader("Rebalancing events")
    st.dataframe(history[history.REBALANCE])
