"""CSV loading."""
import csv
import logging
from decimal import Decimal, InvalidOperation

from shop import config
from shop.models import Order

log = logging.getLogger(__name__)


def load(path: str) -> list[Order]:
    orders = []
    with open(path, newline="", encoding="utf-8") as fh:
        for n, row in enumerate(csv.DictReader(fh), start=2):
            try:
                currency = (row.get("currency") or config.DEFAULT_CURRENCY).strip().upper()
                if currency not in config.RATES:
                    raise ValueError(f"unknown currency {currency}")
                orders.append(Order(row["date"], row["customer"], row["item"],
                                    int(row["qty"]), Decimal(row["price"]), currency))
            except (ValueError, InvalidOperation, KeyError, TypeError) as exc:
                log.warning("%s line %d skipped: %s", path, n, exc)
    return orders


def for_month(orders: list[Order], month: str) -> list[Order]:
    return [o for o in orders if o.date.startswith(month)]
