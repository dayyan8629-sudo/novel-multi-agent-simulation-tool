import random,csv
random.seed(11)
P=[("House Blend 12oz",16),("Ethiopia 12oz",19),("Decaf 12oz",17),("House Blend 5lb",62)]
alias={"House Blend 12oz":["House Blend 12oz","house blend 12 oz","House 12oz","HOUSE BLEND 12OZ "],"Ethiopia 12oz":["Ethiopia 12oz","Ethiopa 12oz","Ethiopia 12 oz"],"Decaf 12oz":["Decaf 12oz","decaf"],"House Blend 5lb":["House Blend 5lb","House 5 lb","House Blend"]}
C=["Maple St Cafe","maple street cafe","Dockside Diner","The Reading Room","online","Online","market","Farmers Mkt"]
rows=[]
for i in range(240):
    m=random.randint(1,6);d=random.randint(1,28);p,pr=random.choices(P,[5,3,1.5,2])[0]
    c=random.choice(C);q=random.randint(1,6)
    wh=c in C[:4]
    u=round(pr*.7,2) if wh else pr
    f=random.choice([f"2026-{m:02d}-{d:02d}",f"{m}/{d}/26",f"{d:02d}/{m:02d}/2026"])
    price=random.choice([f"${u}",f"{u}",f"{u:.2f}"]) if random.random()>.05 else ""
    if random.random()<.04:q=-q
    rows.append([1000+i,f,c,random.choice(alias[p]),q,price,random.choice(["","","","","comp","refund?","pd cash"])])
for r in random.sample(rows,7): rows.insert(random.randrange(len(rows)),list(r))
w=csv.writer(open("sales_messy.csv","w"));w.writerow(["order","date","customer","item","qty","unit price","notes"]);w.writerows(rows)
