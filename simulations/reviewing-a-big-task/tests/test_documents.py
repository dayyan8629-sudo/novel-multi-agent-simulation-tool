from shop import invoice, report
from shop.main import main
from tests.helpers import order


def test_refund_goes_to_credit_note(tmp_path):
    invoice.write_documents([order(qty=2), order(qty=-1)], "X", "2026-01", tmp_path)
    assert "Total 23.80" in (tmp_path / "X_2026-01.txt").read_text()
    credit = (tmp_path / "X_2026-01_credit.txt").read_text()
    assert credit.startswith("CREDIT NOTE") and "Total -11.90" in credit


def test_one_invoice_per_currency(tmp_path):
    invoice.write_documents([order(), order(currency="USD")], "X", "2026-01", tmp_path)
    assert "Total 11.90 USD" in (tmp_path / "X_2026-01_USD.txt").read_text()


def test_report_matches_documents():
    assert report.summary([order(), order(qty=-1)]) == "X: 0.00\n"


def test_cli_end_to_end(tmp_path, capsys):
    assert main(["data/orders.csv", "2026-01", "--out", str(tmp_path)]) == 0
    assert (tmp_path / "Umbrella_2026-01_credit.txt").exists()
    assert "Globex: 610.35" in capsys.readouterr().out
