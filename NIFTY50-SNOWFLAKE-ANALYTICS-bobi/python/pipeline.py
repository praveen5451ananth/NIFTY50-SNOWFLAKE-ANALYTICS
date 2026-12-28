import re, uuid, json
def run(session,batch):
    if not re.fullmatch('[A-Z][A-Z0-9_]{0,39}',batch or ''):
        raise ValueError('Use an uppercase batch folder like B001')
    rid=str(uuid.uuid4())
    def q(stmt,params=None):
        return session.sql(stmt,params=params).collect()
    def val(stmt):
        return q(stmt)[0][0]
    def log(step,status,count=None,msg=None):
        q("INSERT INTO AUDIT.N50_EVENTS(run_id,batch_id,step_name,status,row_count_value,message) VALUES(?,?,?,?,?,?)",
          [rid,batch,step,status,count,msg])
    def event(status,error=None):
        q("""INSERT INTO AUDIT.PIPELINE_RUN (RUN_ID,PIPELINE_NAME,BATCH_ID,RUN_STATUS,ERROR_MESSAGE,COMMENTS)
            VALUES(?,'NIFTY50_DAILY',?,?,?,?)""",[rid,batch,status,error,step])
    step='REGISTER'
    q('BEGIN TRANSACTION')
    event('STARTED')
    q('COMMIT')
    q('BEGIN TRANSACTION')
    try:
        q("UPDATE UTIL.N50_CONTROL SET generation=generation+1 WHERE lock_id=1")
        if val(f"SELECT COUNT(*) FROM AUDIT.N50_EVENTS WHERE batch_id='{batch}' AND step_name='PIPELINE' AND status='SUCCEEDED'"):
            event('SKIPPED')
            q('COMMIT')
            return 'SKIPPED completed batch '+batch
        log('PIPELINE','STARTED')
        step='BRONZE'
        for table,file,n in [('COMPANIES_RAW','stock_metadata.csv',5),('PRICES_RAW','NIFTY50_all.csv',15)]:
            fields=','.join('t.$'+str(i) for i in range(1,n+1))
            q(f"""COPY INTO BRONZE.{table} FROM
                (SELECT '{batch}', METADATA$FILENAME,METADATA$FILE_ROW_NUMBER,{fields}
                 FROM @UTIL.N50_INPUT/{batch}/ t)
                 FILES=('{file}') FILE_FORMAT=(FORMAT_NAME='NIFTY50_DB.UTIL.N50_CSV')
                 ON_ERROR='ABORT_STATEMENT' FORCE=FALSE""")
            count=val(f"SELECT COUNT(*) FROM BRONZE.{table} WHERE batch_id='{batch}'")
            if count==0: raise ValueError('Missing or empty file '+file)
            log('BRONZE','LOADED',count,file)
        step='SILVER'
        for entity,raw in [('COMPANY','COMPANIES_RAW'),('PRICE','PRICES_RAW')]:
            view='SILVER.'+entity+'_CHECK'
            dest='SILVER.'+entity+'_BATCH'
            q(f"""INSERT INTO AUDIT.N50_CHANGES
                SELECT '{rid}','{batch}','SILVER','{entity}',r.source_file||'#'||r.row_no::VARCHAR,
                COALESCE(v.reason,'NORMALIZED'),OBJECT_CONSTRUCT_KEEP_NULL(r.*),OBJECT_CONSTRUCT_KEEP_NULL(v.*),CURRENT_TIMESTAMP()
                FROM BRONZE.{raw} r JOIN {view} v ON v.batch_id=r.batch_id AND v.row_no=r.row_no
                WHERE r.batch_id='{batch}'""")
            q(f"INSERT INTO {dest} SELECT * EXCLUDE(reason) FROM {view} WHERE batch_id='{batch}' AND reason IS NULL")
            accepted=val(f"SELECT COUNT(*) FROM {dest} WHERE batch_id='{batch}'")
            rejected=val(f"SELECT COUNT(*) FROM BRONZE.{raw} WHERE batch_id='{batch}'")-accepted
            log('SILVER','ACCEPTED',accepted,entity)
            log('SILVER','REJECTED',rejected,entity)
            if entity=='COMPANY' and (rejected or not accepted):
                raise ValueError('Invalid company snapshot. Inspect the staged master and retry with a fresh folder.')
        log('SILVER','RECONCILED',accepted+rejected,'PRICE')
        step='GOLD_COMPANY' 
        ts=val("SELECT TO_VARCHAR(SYSDATE(),'YYYY-MM-DD HH24:MI:SS.FF9')")
        stamp=f"TO_TIMESTAMP_NTZ('{ts}','YYYY-MM-DD HH24:MI:SS.FF9')"
        src=f"(SELECT * FROM SILVER.COMPANY_BATCH WHERE batch_id='{batch}')"
        dim='GOLD.DIM_COMPANY'
        diff='(d.industry<>s.industry OR d.symbol<>s.symbol OR d.series<>s.series)'
        q(f"""INSERT INTO AUDIT.N50_CHANGES
          SELECT '{rid}','{batch}','GOLD','COMPANY',s.isin,
          CASE WHEN d.isin IS NULL THEN 'INSERT' WHEN {diff} THEN 'TYPE2' ELSE 'TYPE1' END,
          IFF(d.isin IS NULL,NULL,OBJECT_CONSTRUCT_KEEP_NULL(d.*)),OBJECT_CONSTRUCT_KEEP_NULL(s.*),CURRENT_TIMESTAMP()
          FROM {src} s LEFT JOIN {dim} d ON d.isin=s.isin AND d.is_current
          WHERE d.isin IS NULL OR {diff} OR d.company<>s.company""")
        q(f"""UPDATE {dim} d SET valid_to={stamp},is_current=FALSE FROM {src} s
          WHERE d.isin=s.isin AND d.is_current AND {diff}""")
        q(f"""UPDATE {dim} d SET company=s.company,batch_id=s.batch_id FROM {src} s
          WHERE d.isin=s.isin AND d.is_current AND d.company<>s.company""")
        q(f"""INSERT INTO {dim} SELECT UUID_STRING(),s.isin,s.symbol,s.company,s.industry,s.series,
          {stamp},NULL,TRUE,s.batch_id FROM {src} s
          WHERE NOT EXISTS(SELECT 1 FROM {dim} d WHERE d.isin=s.isin AND d.is_current)""")
        step='GOLD_PRICES'
        src=f"(SELECT * FROM GOLD.INCOMING_PRICES WHERE batch_id='{batch}')"
        fact='GOLD.FACT_STOCK_DAILY'
        key='d.isin=s.isin AND d.trade_date=s.trade_date AND d.series=s.series'
        changed=' OR '.join('d.'+c+' IS DISTINCT FROM s.'+c for c in COLS)
        q(f"""INSERT INTO AUDIT.N50_CHANGES
          SELECT '{rid}','{batch}','GOLD','PRICE',s.isin||'/'||TO_CHAR(s.trade_date,'YYYY-MM-DD')||'/'||s.series,
          IFF(d.isin IS NULL,'INSERT','UPDATE'),IFF(d.isin IS NULL,NULL,OBJECT_CONSTRUCT_KEEP_NULL(d.*)),
          OBJECT_CONSTRUCT_KEEP_NULL(s.*),CURRENT_TIMESTAMP()
          FROM {src} s LEFT JOIN {fact} d ON {key} WHERE d.isin IS NULL OR {changed}""")
        q(f"""MERGE INTO {fact} d USING {src} s ON {key}
          WHEN MATCHED AND ({changed}) THEN UPDATE ALL BY NAME
          WHEN NOT MATCHED THEN INSERT ALL BY NAME""")
        log('GOLD','CHANGED',val(f"SELECT COUNT(*) FROM AUDIT.N50_CHANGES WHERE run_id='{rid}' AND layer_name='GOLD'"))
        if val("""SELECT COUNT(*) FROM (SELECT isin FROM GOLD.DIM_COMPANY GROUP BY isin
                   HAVING SUM(IFF(is_current,1,0))<>1)"""):
            raise ValueError('Dimension uniqueness invariant failed')
        if val("""SELECT COUNT(*) FROM (SELECT isin,trade_date,series FROM GOLD.FACT_STOCK_DAILY
                   GROUP BY 1,2,3 HAVING COUNT(*)>1)"""):
            raise ValueError('Duplicate fact key')
        step='PORTFOLIO' 
        rows=q('SELECT trade_date,industry,sector_return FROM GOLD.FACT_SECTOR_DAILY ORDER BY trade_date')
        config=q("SELECT strategy,sector,initial_nav,threshold,cost_bps,review_frequency FROM GOLD.DIM_STRATEGY ORDER BY strategy,sector")
        baskets={}
        for name,sector,capital,threshold,bps,frequency in config:
            settings=(capital,threshold,bps,frequency)
            params,items=baskets.setdefault(name,(settings,[]))
            if params!=settings:
                raise ValueError("Inconsistent strategy parameters")
            items.append(sector)
        if not baskets:
            raise ValueError("Missing strategy definitions")
        result=[]
        for name,(params,items) in baskets.items():
            result.extend(simulate(rows,{name:items},*params))
        q('DELETE FROM GOLD.PORTFOLIO_DAILY')
        for i in range(0,len(result),500):
            q("""INSERT INTO GOLD.PORTFOLIO_DAILY
              SELECT ?, f.value[0]::VARCHAR,TO_DATE(f.value[1]::VARCHAR,'YYYY-MM-DD'),f.value[2]::FLOAT,f.value[3]::FLOAT,
              f.value[4]::BOOLEAN,f.value[5]::FLOAT,f.value[6]
              FROM TABLE(FLATTEN(INPUT=>PARSE_JSON(?))) f""",[rid,json.dumps(result[i:i+500])])
        log(step,'PUBLISHED',len(result))
        q("UPDATE UTIL.N50_CONTROL SET last_batch=?,high_water_date=(SELECT MAX(trade_date) FROM GOLD.FACT_STOCK_DAILY) WHERE lock_id=1",[batch])
        log('PIPELINE','SUCCEEDED')
        event('SUCCESS')
        q('COMMIT')
        return 'SUCCEEDED '+rid
    except Exception as e:
        q('ROLLBACK')
        q('BEGIN TRANSACTION')
        event('FAILED',step+' / '+type(e).__name__+' (see query history)')
        log(step,'FAILED',msg=type(e).__name__+'; transaction rolled back. See CALL error.')
        q('COMMIT')
        raise
