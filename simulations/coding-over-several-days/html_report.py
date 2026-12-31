import html
from billing import rate_for, total

CSS = "body{font:15px sans-serif;max-width:640px;margin:40px auto}td{padding:6px;border-bottom:1px solid #ddd}.r{text-align:right}"

def page(db, client, number):
    es = sorted((e for e in db["entries"] if e["client"] == client), key=lambda e: e["date"])
    rate = rate_for(db, client)
    rows = "".join(
        f'<tr><td>{e["date"]}<td>{html.escape(e["note"])}<td class=r>{e["minutes"] / 60:.2f}h'
        f'<td class=r>${e["minutes"] / 60 * rate:.2f}' for e in es)
    mins, amount = total(es, db)
    return (f"<!doctype html><style>{CSS}</style><h1>Invoice {number}</h1><p>{html.escape(client)}</p><table>{rows}"
            f"<tr><td><b>Total<td><td class=r>{mins / 60:.2f}h<td class=r>${amount:.2f}</table>")
