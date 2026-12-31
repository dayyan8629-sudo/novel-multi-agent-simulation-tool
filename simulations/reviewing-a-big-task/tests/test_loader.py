from shop import loader


def test_bad_rows_skipped_and_logged(tmp_path, caplog):
    f = tmp_path / "o.csv"
    f.write_text("date,customer,item,qty,price\n2026-01-01,X,a,1,2.50\n2026-01-01,X,b,,1\n")
    assert len(loader.load(str(f))) == 1
    assert "line 3 skipped" in caplog.text


def test_currency_defaults_to_eur(tmp_path):
    f = tmp_path / "o.csv"
    f.write_text("date,customer,item,qty,price\n2026-01-01,X,a,1,2.50\n")
    assert loader.load(str(f))[0].currency == "EUR"
