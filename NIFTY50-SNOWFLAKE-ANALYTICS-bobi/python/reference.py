"""Build review copies of the seed data. Run from the project root."""
import csv,json,zipfile,sys,io
from pathlib import Path
def write(name,header,rows):
    with open('seeds/'+name+'.csv','w',newline='',encoding='utf8') as f:
        w=csv.writer(f);w.writerow(header);w.writerows(rows)
z=zipfile.ZipFile(sys.argv[1])
r=csv.reader(io.TextIOWrapper(z.open('stock_metadata.csv'),encoding='utf-8-sig'))
head=next(r);meta=list(r)
write('company_master',head,meta)
sectors=sorted({x[1] for x in meta})
write('sector_master',['sector'],[[x] for x in sectors])
write('industry_sector_map',['industry','sector'],[(x,x) for x in sectors])
write('symbol_alias',['legacy','symbol'],json.loads(Path('config/aliases.json').read_text()).items())
write('strategy_master',['strategy','sector','target_weight'],[(k,s,1/len(v)) for k,v in json.loads(Path('config/strategies.json').read_text()).items() for s in v])
