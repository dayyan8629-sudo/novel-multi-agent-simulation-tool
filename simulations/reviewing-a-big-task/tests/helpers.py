from decimal import Decimal

from shop.models import Order


def order(customer="X", qty=1, price="10.00", currency="EUR", item="thing", date="2026-01-05"):
    return Order(date, customer, item, qty, Decimal(price), currency)
