"""Monthly summary, converted to EUR."""
from decimal import Decimal

from shop import pricing
from shop.models import Order


def summary(orders: list[Order]) -> str:
    result = []
    for customer in sorted({o.customer for o in orders}):
        total = Decimal(0)
        for cur in {o.currency for o in orders if o.customer == customer}:
            total += pricing.to_eur(pricing.totals(orders, customer, cur).gross, cur)
        result.append(f"{customer}: {total:.2f}")
    return "\n".join(result) + "\n"
