import json, os
PATH = os.environ.get("HOURS_DB", "hours.json")

def load():
    if not os.path.exists(PATH):
        return {"entries": [], "rate": 80, "rates": {}}
    with open(PATH) as f:
        return json.load(f)

def save(db):
    with open(PATH, "w") as f:
        json.dump(db, f, indent=1)
