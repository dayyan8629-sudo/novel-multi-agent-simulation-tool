import subprocess,sys,random,re,os,shutil
B="/tmp/claude-0/s/666548580803/scratchpad/sim-reviewer/"
random.seed(1)
def run(code,d,csv):
    return subprocess.run([sys.executable,"-c",code,csv],cwd=B+d,capture_output=True,text=True)
rows=[("C%d"%i if i%2 else "ACME",random.randint(1,30),round(random.uniform(.05,60),3 if i%5==0 else 2)) for i in range(2000)]
# one customer per row: per-order comparison
import json; json.dump(rows,open(B+"rows.json","w"))
old="""import json;from shop.billing import calc
print(json.dumps(["%.2f"%calc([{"customer":c,"qty":q,"price":p}],c)[2] for c,q,p in json.load(open("../rows.json"))]))"""
new="""import json;from decimal import Decimal as D;from shop.pricing import totals;from shop.models import Order
print(json.dumps(["%.2f"%totals([Order("d",c,"i",q,D(str(p)))],c,"EUR").gross for c,q,p in json.load(open("../rows.json"))]))"""
o=json.loads(run(old,"old","").stdout);n=json.loads(run(new,"repo","").stdout)
d=[(r,a,b) for r,a,b in zip(rows,o,n) if a!=b]
print("differential invoices differing",len(d),"/",len(rows),d[:4])
H="date,customer,item,qty,price,currency\n"
def cli(name,body,enc="utf-8"):
    open(B+"t.csv","wb").write((H+body).encode(enc))
    for d in("old","repo"):
        shutil.rmtree(B+d+"/out",ignore_errors=True)
        r=subprocess.run([sys.executable,"-m","shop.main","../t.csv","2026-01"],cwd=B+d,capture_output=True,text=True)
        print("==",name,d,"rc",r.returncode,"|",r.stdout.strip().replace("\n"," / ")[-230:],"|",r.stderr.strip()[-160:],"|",sorted(os.listdir(B+d+"/out")) if os.path.exists(B+d+"/out") else None)
cli("bulk refund","2026-01-01,X,a,20,10,\n2026-01-02,X,a,-20,10,\n")
cli("unknown cur","2026-01-01,X,a,1,10,SEK\n")
cli("latin1","2026-01-01,Müller,a,1,10,\n","latin-1")
cli("nan","2026-01-01,X,a,1,NaN,\n")
cli("stock","2026-01-20,Umbrella,filter,10,7.77,\n2026-01-22,Umbrella,filter,-2,7.77,\n")
