import unittest, billing, report
DB = {"rate": 80, "entries": [
    dict(client="acme", minutes=50, note="call", date="2026-11-03"),
    dict(client="acme", minutes=20, note="fix", date="2026-11-04"),
    dict(client="bolt", minutes=61, note="design", date="2026-12-01")]}
class T(unittest.TestCase):
    def test_rates(self): self.assertEqual(billing.total(DB["entries"][2:], {"rate": 80, "rates": {"bolt": 60}}), (61, 61.0))
    def test_total(self): self.assertEqual(billing.total(DB["entries"][:2], DB), (70, 93.33))
    def test_report(self): self.assertIn("TOTAL 1.17h $93.33", report.text(DB, "acme"))
if __name__ == "__main__": unittest.main()
