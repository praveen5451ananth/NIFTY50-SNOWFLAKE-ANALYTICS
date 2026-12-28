"""Extract and check the historical batch locally without modifying either source file."""
from pathlib import Path
import sys,zipfile,csv,io
z=zipfile.ZipFile(sys.argv[1])
out=Path('data/B001')
raw={}
for name,header,count in [
('NIFTY50_all.csv','Date,Symbol,Series,Prev Close,Open,High,Low,Last,Close,VWAP,Volume,Turnover,Trades,Deliverable Volume,%Deliverble',235192),
('stock_metadata.csv','Company Name,Industry,Symbol,Series,ISIN Code',50)]:
    raw[name]=z.read(name)
    reader=csv.reader(io.TextIOWrapper(io.BytesIO(raw[name]),encoding='utf-8-sig'))
    h=next(reader)
    if h!=header.split(','):raise ValueError('Unexpected header '+name)
    n=0
    for row in reader:
        n+=1
        if len(row)!=len(h) or '__N50_RESERVED_NULL_7C21__' in row:raise ValueError((name,n))
    if n!=count:raise ValueError((name,n))
out.mkdir(parents=True,exist_ok=False)
for f,b in raw.items():(out/f).write_bytes(b)
print('Validated input files in',out)
