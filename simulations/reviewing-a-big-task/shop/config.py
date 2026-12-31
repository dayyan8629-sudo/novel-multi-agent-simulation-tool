"""Business rules in one place."""
from decimal import Decimal

TAX_RATE = Decimal("0.19")
BULK_THRESHOLD = 10  # discount applies above this quantity
BULK_DISCOUNT = Decimal("0.05")
KEY_ACCOUNTS = frozenset({"ACME", "Globex"})
KEY_ACCOUNT_DISCOUNT = Decimal("0.10")
PAYMENT_DAYS = 14
DEFAULT_CURRENCY = "EUR"
# Units of foreign currency per 1 EUR
RATES = {
    "EUR": Decimal("1"),
    "USD": Decimal("1.08"),
    "GBP": Decimal("0.85"),
    "CHF": Decimal("0.95"),
}
