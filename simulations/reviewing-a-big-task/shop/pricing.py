"""The single pricing engine used by invoices, credit notes, mail and reports."""
from decimal import ROUND_HALF_UP, Decimal
from typing import Iterable

from shop import config
from shop.models import Order, Totals

CENT = Decimal("0.01")


def quantize(x: Decimal) -> Decimal:
    return x.quantize(CENT, rounding=ROUND_HALF_UP)


def line_total(order: Order) -> Decimal:
    amount = order.qty * order.price
    if order.qty > config.BULK_THRESHOLD:
        amount *= 1 - config.BULK_DISCOUNT
    return quantize(amount)


def totals(orders: Iterable[Order], customer: str, currency: str) -> Totals:
    net = sum((line_total(o) for o in orders
               if o.customer == customer and o.currency == currency), Decimal(0))
    if customer in config.KEY_ACCOUNTS:
        net *= 1 - config.KEY_ACCOUNT_DISCOUNT
    net = quantize(net)
    tax = quantize(net * config.TAX_RATE)
    return Totals(net, tax, net + tax, currency)


def to_eur(amount: Decimal, currency: str) -> Decimal:
    return quantize(amount / config.RATES[currency])
