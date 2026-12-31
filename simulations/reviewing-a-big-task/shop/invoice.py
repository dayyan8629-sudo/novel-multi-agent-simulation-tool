"""Rendering and writing of invoices and credit notes."""
import datetime
from pathlib import Path

from shop import pricing
from shop.models import Order, Totals


def render(title: str, lines: list[Order], customer: str, month: str, t: Totals) -> str:
    out = [f"{title} {customer} {month}", f"Date: {datetime.date.today().isoformat()}"]
    out += [f"{o.item:<12} {o.qty:4d} x {o.price:8.2f}" for o in lines]
    suffix = "" if t.currency == "EUR" else f" {t.currency}"
    out += [f"Net   {t.net:.2f}{suffix}", f"Tax   {t.tax:.2f}{suffix}",
            f"Total {t.gross:.2f}{suffix}"]
    return "\n".join(out) + "\n"


def write_documents(orders: list[Order], customer: str, month: str, out_dir: Path) -> list[tuple[str, Totals]]:
    """Write one invoice and/or credit note per currency; return (kind, totals)."""
    out_dir.mkdir(parents=True, exist_ok=True)
    written = []
    mine = [o for o in orders if o.customer == customer]
    for currency in sorted({o.currency for o in mine}):
        for kind, refund in (("INVOICE", False), ("CREDIT NOTE", True)):
            lines = [o for o in mine if o.currency == currency and o.is_refund == refund]
            if not lines:
                continue
            t = pricing.totals(lines, customer, currency)
            name = f"{customer}_{month}"
            if currency != "EUR":
                name += f"_{currency}"
            if refund:
                name += "_credit"
            (out_dir / f"{name}.txt").write_text(render(kind, lines, customer, month, t), encoding="utf-8")
            written.append((kind, t))
    return written
