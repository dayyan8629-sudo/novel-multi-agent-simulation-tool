import argparse, datetime
import store, report, html_report

def main(argv=None):
    p = argparse.ArgumentParser(prog="hours")
    s = p.add_subparsers(dest="cmd", required=True)
    a = s.add_parser("add"); a.add_argument("client"); a.add_argument("minutes", type=int); a.add_argument("note")
    a.add_argument("--date", default=datetime.date.today().isoformat())
    h = s.add_parser("html"); h.add_argument("client")
    r = s.add_parser("report"); r.add_argument("client", nargs="?")
    t = s.add_parser("rate"); t.add_argument("client"); t.add_argument("amount", type=float)
    ns = p.parse_args(argv)
    db = store.load()
    if ns.cmd == "add":
        db["entries"].append(dict(client=ns.client, minutes=ns.minutes, note=ns.note, date=ns.date))
        store.save(db)
    elif ns.cmd == "rate":
        db.setdefault("rates", {})[ns.client] = ns.amount
        store.save(db)
    elif ns.cmd == "html":
        db["last_invoice"] = db.get("last_invoice", 0) + 1
        store.save(db)
        with open(f"{ns.client}.html", "w") as f:
            f.write(html_report.page(db, ns.client, db["last_invoice"]))
        print(f"wrote {ns.client}.html")
    else:
        print(report.text(db, ns.client))

if __name__ == "__main__":
    main()
