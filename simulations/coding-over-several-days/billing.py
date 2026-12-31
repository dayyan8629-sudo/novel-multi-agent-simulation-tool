import math

def round_quarter(minutes):
    return math.ceil(minutes / 15) * 15

def rate_for(db, client):
    return db.get("rates", {}).get(client, db["rate"])

def total(entries, db):
    mins = sum(round_quarter(e["minutes"]) for e in entries)
    amount = sum(round_quarter(e["minutes"]) / 60 * rate_for(db, e["client"]) for e in entries)
    return mins, round(amount, 2)
