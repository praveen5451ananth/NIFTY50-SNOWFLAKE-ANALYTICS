import unittest
from test_project import simulate
class PortfolioCases(unittest.TestCase):
    def test_quarterly(self):
        out=list(simulate([('2020-01-01','A',0),('2020-01-01','B',0),('2020-02-01','A',.5),('2020-04-01','A',0)],{'X':['A','B']},frequency='QUARTERLY'))
        self.assertEqual([r[4] for r in out],[False,False,True])
    def test_bad_config(self):
        for config in [dict(threshold=-.1),dict(bps=-5),dict(capital=0),dict(frequency='DAILY')]:
            with self.assertRaises(ValueError):list(simulate([],{'T':['A']},**config))
    def test_basket(self):
        with self.assertRaises(ValueError):list(simulate([],{'T':['A','A']}))
    def test_partial_availability(self):
        self.assertEqual(list(simulate([('2020-01-01','A',.1)],{'X':['A','B']})),[])
