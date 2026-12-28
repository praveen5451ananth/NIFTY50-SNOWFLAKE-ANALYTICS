"""Run with the original dataset ZIP. No third-party imports."""
import zipfile, csv, io, sys, collections, json
from pathlib import Path
from decimal import Decimal
from datetime import date
def profile(path):
    z=zipfile.ZipFile(path)
    def read(f):
        r=csv.reader(io.TextIOWrapper(z.open(f),encoding='utf-8-sig'))
        next(r)
        return r
    meta={r[2]:r for r in read('stock_metadata.csv')}
    alias={}
    keys=set()
    for s in meta:
        for r in read(s.replace('&','')+'.csv'):
            assert alias.setdefault(r[1],s)==s
            keys.add(tuple(r[:3]))
    seen=set(); rejected=collections.Counter(); nulls=collections.Counter(); dates=[]
    for r in read('NIFTY50_all.csv'):
        assert len(r)==15
        dt,s,series=r[:3]; dates.append(date.fromisoformat(dt))
        keys.remove(tuple(r[:3]))
        k=dt,alias[s],series
        nulls.update(i for i,v in enumerate(r) if not v)
        op,hi,lo,cl,vol=map(Decimal,[r[i] for i in [4,5,6,8,10]])
        if min(op,hi,lo,cl)<=0 or hi<max(op,cl) or lo>min(op,cl) or vol<0: rejected['price_or_volume']+=1
        if k in seen:rejected['duplicate']+=1
        seen.add(k)
    assert not keys and len(meta)==50 and len(dates)==235192
    print(len(dates),min(dates),max(dates),len(alias),len(seen),nulls,rejected)
    return {k:v for k,v in sorted(alias.items()) if k!=v}
if __name__=='__main__':
    a=profile(sys.argv[1]);print(a)
    p=Path(__file__).resolve().parents[1]/'config/aliases.json'
    if p.exists():assert a==json.loads(p.read_text())
    else:p.write_text(json.dumps(a,indent=2)+'\n')
