from billing import total

def text(db, client=None):
    es = [e for e in db["entries"] if client in (None, e["client"])]
    out = []
    for c in dict.fromkeys(e["client"] for e in es):
        group = [e for e in es if e["client"] == c]
        out += [f'{e["date"]} {c} {e["minutes"]}m {e["note"]}' for e in group]
        m, a = total(group, db)
        out.append(f"  subtotal {c}: {m}m ${a:.2f}")
    mins, amount = total(es, db)
    out.append(f"TOTAL {mins / 60:.2f}h ${amount:.2f}")
    return "\n".join(out)
