"""Optional VM job. Use an approved named Snowflake connection with the pipeline role."""
import argparse,re
def main():
    p=argparse.ArgumentParser()
    p.add_argument('batch')
    p.add_argument('--connection',default='nifty50')
    a=p.parse_args()
    if not re.fullmatch('[A-Z][A-Z0-9_]{0,39}',a.batch):p.error('Invalid batch ID')
    import snowflake.connector
    with snowflake.connector.connect(connection_name=a.connection,role='NIFTY50_PIPELINE_ROLE',warehouse='NIFTY50_WH') as conn:
        with conn.cursor() as cur:
            cur.execute('USE SECONDARY ROLES NONE')
            print(cur.execute('CALL NIFTY50_DB.UTIL.RUN_N50(%s)',(a.batch,)).fetchone()[0])
if __name__=='__main__':main()
