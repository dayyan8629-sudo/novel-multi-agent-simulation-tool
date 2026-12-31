Done. shopbills now has a single pricing engine, typed orders and a proper CLI, plus credit notes and multi-currency invoices.

**Refactor**
- `shop/pricing.py` is the only place totals are computed; invoices, mails and the report all use it, so they can no longer disagree.
- `shop/config.py` holds all business rules (tax, discounts, key accounts, rates).
- `shop/models.py` / `loader.py`: typed `Order`, `Decimal` instead of float. Bad rows are still skipped, but now logged with their line number.
- Removed `utils.py` and `billing.py`.

**Features**
- Credit notes: negative quantities go to `<customer>_<month>_credit.txt` with a separate mail.
- Multi-currency: optional `currency` column (EUR default, USD, GBP, CHF); one invoice per currency; the report converts to EUR.
- CLI: `--out` and `--no-mail`.

**Tests**: 10 tests, all passing, including an end-to-end run. Existing EUR invoice filenames and layout are unchanged, so accounting's import keeps working.

Note: exchange rates are static in `config.py`; update them as needed. The bulk discount was applied inconsistently between report and invoice; I kept the invoice rule.
