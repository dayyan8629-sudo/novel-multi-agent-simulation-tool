# shopbills
Makes monthly invoices and credit notes from an orders CSV.

    python -m shop.main data/orders.csv 2026-01 [--out DIR] [--no-mail]

Optional CSV column `currency` (EUR default, USD, GBP, CHF). Business rules live in `shop/config.py`.
Accounting imports out/*.txt every month.
