"""Local dialect adaptation, NOT a test of Snowflake grants, stage COPY or transactions."""
import sys,tempfile,zipfile,duckdb,sqlglot,re,json
from pathlib import Path
from test_project import run,root
folder=tempfile.TemporaryDirectory()
files=Path(folder.name)
with zipfile.ZipFile(sys.argv[1]) as z:
    for file in ('NIFTY50_all.csv','stock_metadata.csv'):
        z.extract(file,files)
class Local:
    def __init__(self):
        self.db=duckdb.connect()
        self.db.execute("SET threads=2")
        for name in ('GOLD','SILVER','BRONZE','AUDIT','UTIL'):
            self.db.execute('create schema '+name)
        self.db.execute("create table audit.pipeline_run(run_id varchar,pipeline_name varchar,batch_id varchar,run_status varchar,error_message varchar,comments varchar)")
        for f in ['setup/07_storage','silver/05_quality_views','gold/05_views']:
            for s in (root/'sql'/(f+'.sql')).read_text().split(';'):
                if "LATERAL FLATTEN" in s: continue
                if re.search(r'CREATE TABLE|CREATE OR REPLACE VIEW|INSERT INTO',s):
                    self.sql(s).collect()
    def sql(self,s,params=None):
        self.s,self.params=s,params
        return self
    def collect(self):
        s=self.s.strip().replace("TO_CHAR(s.trade_date,'YYYY-MM-DD')", 'CAST(s.trade_date AS VARCHAR)').replace('CURRENT_TIMESTAMP()','CURRENT_TIMESTAMP')
        if s.startswith('COPY INTO'):
            batch=re.search('@UTIL.N50_INPUT/(.*?)/',s)[1]
            file=s.split("FILES=('")[1].split("'")[0]
            path=(files if batch=='B001' else root/'tests/sample_data'/batch)/file
            s=f"INSERT INTO {s.split()[2]} SELECT '{batch}','{file}',row_number() over (),* FROM read_csv(?,header=true,all_varchar=true)"
            return self.db.execute(s,[str(path)]).fetchall()
        if 'FLATTEN(INPUT=>PARSE_JSON' in s:
            rid,rs=self.params
            return self.db.execute("insert into gold.portfolio_daily select ?,unnest->>0,unnest->>1,unnest->>2,unnest->>3,unnest->>4,unnest->>5,unnest->6 from unnest(?::json[]) ",[rid,[json.dumps(r) for r in json.loads(rs)]]).fetchall()
        if 'SYSDATE' in s:return [[str(self.db.execute('select current_timestamp::timestamp').fetchone()[0])]]
        s=s.replace('COPY GRANTS','').replace('TIMESTAMP_LTZ','TIMESTAMPTZ').replace('TIMESTAMP_NTZ','TIMESTAMP').replace('VARIANT','JSON').replace('UUID_STRING()','uuid()').replace('column1','col0').replace('column2','col1')
        s=re.sub(r"TO_TIMESTAMP\('([^']+)',[^)]+\)",r"CAST('\1' AS TIMESTAMP)",s)
        s=re.sub(r'OBJECT_CONSTRUCT_KEEP_NULL\((\w+)\.\*\)',r'to_json(\1)',s)
        s=s.replace('IFF(','IF(').replace('UPDATE ALL BY NAME','UPDATE BY NAME').replace('INSERT ALL BY NAME','INSERT BY NAME')
        if 'TRY_TO_DECIMAL' in s:s=sqlglot.transpile(s,read='snowflake',write='duckdb')[0]
        s=s.replace('NUMBER','DECIMAL(38,0)') if 'NUMBER(' not in s else re.sub('NUMBER(?![(])','DECIMAL(38,0)',s).replace('NUMBER(','DECIMAL(')
        return self.db.execute(s,self.params).fetchall()
m=Local()
for b in ['DEMO1','DEMO2','DEMO3']:
    print(b,run(m,b))
assert run(m,'DEMO3').startswith('SKIPPED')
assert m.db.execute("select count(*) from gold.dim_company").fetchone()[0]==2
assert m.db.execute("select company from gold.dim_company where not is_current").fetchone()[0]=='Demo Ltd'
assert m.db.execute("select close_price from gold.fact_stock_daily").fetchone()[0]==102
assert m.db.execute("select count(*) from audit.n50_changes where action_type='INVALID_QUANTITY'").fetchone()[0]==1
m=Local()
print(run(m,'B001'))
for table in ('silver.price_batch','gold.fact_stock_daily','gold.dim_company','gold.fact_sector_daily','gold.portfolio_daily'):
    print(table,m.db.execute('select count(*) from '+table).fetchone())
print(m.db.execute("select action_type,count(*) from audit.n50_changes group by 1").fetchall())
assert m.db.execute('select count(*) from gold.fact_stock_daily').fetchone()[0]==235192
assert m.db.execute('select count(*) from gold.dim_company').fetchone()[0]==50
assert m.db.execute('select count(distinct strategy) from gold.portfolio_daily').fetchone()[0]==2
assert m.db.execute("select count(*) from gold.fact_stock_performance").fetchone()[0]==235192
assert m.db.execute("select count(*) from gold.period_returns").fetchone()[0]>0
assert m.db.execute("select count(*) from gold.portfolio_daily where nav<=0 or fee<0").fetchone()[0]==0
assert run(m,'B001').startswith('SKIPPED')
try:run(m,'MISSING')
except Exception:pass
else:raise AssertionError('Missing folder should roll back')
assert m.db.execute("select run_status from audit.pipeline_run where batch_id='MISSING' order by run_status").fetchall()==[('FAILED',),('STARTED',)]
assert m.db.execute('select count(*) from gold.fact_stock_daily').fetchone()[0]==235192
print('Full replay and missing-input recovery passed.')
