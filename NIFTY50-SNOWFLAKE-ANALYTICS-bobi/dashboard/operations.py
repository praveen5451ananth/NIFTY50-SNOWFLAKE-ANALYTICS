"""Separate Streamlit app for the auditor audience."""
import streamlit as st
from snowflake.snowpark.context import get_active_session
st.set_page_config(page_title='NIFTY50 | Operations',layout='wide')
db=get_active_session()
def query(sql,*args):return db.sql(sql,params=list(args)).to_pandas()
st.title('Pipeline operations')
page=st.sidebar.radio('Inspect',['Pipeline monitoring','Data quality'])
if page=='Pipeline monitoring':
    runs=query("""SELECT RUN_ID,BATCH_ID,RUN_STATUS,EVENT_TIME,ERROR_MESSAGE FROM NIFTY50_DB.AUDIT.PIPELINE_RUN
     QUALIFY ROW_NUMBER() OVER(PARTITION BY RUN_ID ORDER BY EVENT_TIME DESC,IFF(RUN_STATUS='STARTED',1,0))=1
     ORDER BY EVENT_TIME DESC LIMIT 100""")
    st.dataframe(runs)
    if not runs.empty:
        r=st.selectbox('Run ID',runs.RUN_ID.tolist())
        st.dataframe(query("SELECT * FROM NIFTY50_DB.AUDIT.STEP_AUDIT WHERE RUN_ID=? ORDER BY EVENT_TIME",r))
else:
    dq=query('SELECT * FROM NIFTY50_DB.AUDIT.DQ_RULE_LOG ORDER BY BATCH_ID DESC')
    st.dataframe(dq)
    if not dq.empty:
        batch=st.selectbox('Batch',dq.BATCH_ID.unique().tolist())
        st.dataframe(query("""SELECT RECORD_KEY,ACTION_TYPE FROM NIFTY50_DB.AUDIT.DQ_REJECTED_ROWS
          WHERE BATCH_ID=? ORDER BY RECORD_KEY LIMIT 100""",batch))
