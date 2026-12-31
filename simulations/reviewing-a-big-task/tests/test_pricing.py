from decimal import Decimal as D

from shop import pricing
from tests.helpers import order


def test_basic():
    t = pricing.totals([order()], "X", "EUR")
    assert (t.net, t.tax, t.gross) == (D("10.00"), D("1.90"), D("11.90"))


def test_bulk_discount_applies_above_threshold():
    assert pricing.line_total(order(qty=10)) == D("100.00")
    assert pricing.line_total(order(qty=11)) == D("104.50")


def test_key_account_discount():
    assert pricing.totals([order("ACME")], "ACME", "EUR").net == D("9.00")


def test_conversion():
    assert pricing.to_eur(D("10.80"), "USD") == D("10.00")
