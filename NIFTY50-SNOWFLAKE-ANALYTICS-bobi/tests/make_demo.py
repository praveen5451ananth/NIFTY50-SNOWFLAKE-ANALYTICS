import csv
from pathlib import Path
for i in [1,2,3]:
    d=Path(__file__).resolve().parent/'sample_data'/('DEMO'+str(i));d.mkdir(parents=True,exist_ok=True)
    with (d/'stock_metadata.csv').open('w',newline='') as f:
        csv.writer(f).writerows([['Company Name','Industry','Symbol','Series','ISIN Code'],
          ['Demo' if i==1 else 'Demo Ltd','IT' if i<3 else 'ENERGY','DEMO','EQ','IN0000000001']])
    with (d/'NIFTY50_all.csv').open('w',newline='') as f:
        csv.writer(f).writerows(['Date,Symbol,Series,Prev Close,Open,High,Low,Last,Close,VWAP,Volume,Turnover,Trades,Deliverable Volume,%Deliverble'.split(','),
        ['2021-04-01','DEMO','EQ',98,100,110,90,102,101 if i==1 else 102,100,100 if i<3 else -1,10000,'','','']])
