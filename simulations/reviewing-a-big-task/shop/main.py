"""Command line entry point."""
import argparse
import logging
from pathlib import Path

from shop import invoice, loader, mailer, report


def main(argv=None) -> int:
    p = argparse.ArgumentParser(prog="shopbills")
    p.add_argument("orders")
    p.add_argument("month", help="YYYY-MM")
    p.add_argument("--out", type=Path, default=Path("out"))
    p.add_argument("--no-mail", action="store_true")
    a = p.parse_args(argv)
    logging.basicConfig(level=logging.WARNING)
    orders = loader.for_month(loader.load(a.orders), a.month)
    for customer in sorted({o.customer for o in orders}):
        for kind, t in invoice.write_documents(orders, customer, a.month, a.out):
            if not a.no_mail:
                mailer.send(kind, customer, t)
    print(report.summary(orders))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
