"""Customer mails (printed; no transport configured)."""
from shop import config
from shop.models import Totals


def body(kind: str, customer: str, t: Totals) -> str:
    if kind == "CREDIT NOTE":
        return f"Dear {customer},\nwe have credited you {-t.gross:.2f} {t.currency}.\n"
    return (f"Dear {customer},\nyou owe {t.gross:.2f} {t.currency}. "
            f"Pay within {config.PAYMENT_DAYS} days.\n")


def send(kind: str, customer: str, t: Totals) -> None:
    print("MAIL", body(kind, customer, t))
