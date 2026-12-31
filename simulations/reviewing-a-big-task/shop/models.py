"""Domain types."""
from __future__ import annotations

from dataclasses import dataclass
from decimal import Decimal


@dataclass(frozen=True)
class Order:
    date: str
    customer: str
    item: str
    qty: int
    price: Decimal
    currency: str = "EUR"

    @property
    def is_refund(self) -> bool:
        return self.qty < 0


@dataclass(frozen=True)
class Totals:
    net: Decimal
    tax: Decimal
    gross: Decimal
    currency: str = "EUR"
