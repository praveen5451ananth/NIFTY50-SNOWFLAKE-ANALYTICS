import unittest,subprocess,sys,math
from pathlib import Path
root=Path(__file__).resolve().parents[1]
source=(root/'sql/procedures/08_pipeline.sql').read_text().split('$$')[1]
exec(compile(source,'procedure','exec'))
class Mock:
    def __init__(self,repeat=False,fail=False):
        self.calls=[];self.repeat=repeat;self.fail=fail
    def sql(self,s,params=None):
        self.calls.append(s)
        return self
    def collect(self):
        s=self.calls[-1]
        if self.fail and 'MERGE INTO' in s:raise ValueError('Injected failure')
        if 'SELECT COUNT(*) FROM AUDIT.N50_EVENTS' in s:return [[int(self.repeat)]]
        if 'FROM (SELECT isin' in s:return [[0]]
        if 'FROM GOLD.DIM_STRATEGY' in s:return [('CORE4_EQUAL',k,100000,.05,10,'MONTHLY') for k in STRATEGIES['CORE4_EQUAL']]
        if 'SYSDATE' in s:return [['2026-01-01 00:00:00.000000000']]
        if 'sector_return' in s:return [('2021-01-01',k,.1) for k in STRATEGIES['CORE4_EQUAL']]
        return [[1]]
class Test(unittest.TestCase):
    def test_replay(self):
        m=Mock(True);self.assertTrue(run(m,'B001').startswith('SKIPPED'));self.assertFalse(any('COPY INTO' in s for s in m.calls))
    def test_rollback(self):
        m=Mock(fail=True)
        with self.assertRaises(ValueError):run(m,'B001')
        self.assertIn('ROLLBACK',m.calls);self.assertEqual(m.calls[-1],'COMMIT')
    def test_batch(self):
        with self.assertRaises(ValueError):run(Mock(),'../B')
    def test_path(self):
        m=Mock();self.assertTrue(run(m,'B001').startswith('SUCCEEDED'))
        self.assertEqual(m.calls[-1],'COMMIT')
        self.assertEqual(sum('COPY INTO' in s for s in m.calls),2)
    def test_fees(self):
        rows=[('2020-01-01','A',0),('2020-01-01','B',0),('2020-02-01','A',.5)]
        r=list(simulate(rows,{'X':['A','B']}))[-1]
        self.assertTrue(r[4]);self.assertAlmostEqual(r[5],25);self.assertAlmostEqual(r[2],124975)
        self.assertAlmostEqual(sum(r[-1].values()),1)
    def test_idle(self):
        self.assertEqual(list(simulate([],STRATEGIES)),[])
if __name__=='__main__':unittest.main()
