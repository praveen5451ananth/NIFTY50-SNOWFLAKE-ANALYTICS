def simulate(rows, strategies, capital=100000.0, threshold=0.05, bps=10, frequency='MONTHLY'):
    """Sector baskets, calendar review, proportional trading fees."""
    if capital<=0 or not 0<=threshold<=1 or not 0<=bps<10000:
        raise ValueError('Invalid simulation inputs')
    if frequency not in ('MONTHLY','QUARTERLY'):
        raise ValueError('Unknown frequency')
    dates={}
    for day,sector,ret in rows:
        if ret is not None:
            dates.setdefault(str(day),{})[sector]=float(ret)
    for name,sectors in strategies.items():
        if not sectors or len(set(sectors))!=len(sectors):
            raise ValueError('Invalid basket')
        n=len(sectors)
        month=None
        for day in sorted(dates):
            returns=dates[day]
            fee=0.0
            if month is None:
                if not all(s in returns for s in sectors):
                    continue
                live=[capital/n]*n
                hold=live.copy()
            else:
                for i,s in enumerate(sectors):
                    live[i]*=1+returns.get(s,0)
                    hold[i]*=1+returns.get(s,0)
            nav=sum(live)
            period=day[:7] if frequency=='MONTHLY' else (day[:4],(int(day[5:7])-1)//3)
            trade=bool(month and period!=month and max(abs(v/nav-1/n) for v in live)>=threshold)
            if trade:
                fee=sum(abs(v-nav/n) for v in live)*bps/10000
                live=[(nav-fee)/n]*n
            month=period
            yield [name,day,sum(live),sum(hold),trade,fee,dict(zip(sectors,[v/sum(live) for v in live]))]
