import pandas as pd,re
r=pd.read_csv("sales_messy.csv");print("rows",len(r),"exact dup rows",r.duplicated().sum(),"dup ids",r.order.duplicated().sum())
def item(s):
    s=s.strip().lower()
    if s.startswith("eth"):return "Ethiopia 12oz"
    if s.startswith("decaf"):return "Decaf 12oz"
    return "House 5lb" if "5" in s else ("House 12oz" if "12" in s else "House ?")
def cust(s):
    s=s.lower()
    return "Maple St" if s.startswith("maple") else "Market" if "m" in s and ("market" in s or "mkt" in s) else s.title()
r["i"]=r["item"].map(item);r["c"]=r.customer.map(cust)
r["p"]=pd.to_numeric(r["unit price"].astype(str).str.replace("$",""),errors="coerce")
def dt(s,dayfirst4):
    if "-" in s:return s[:7]
    a,b,y=s.split("/")
    m=int(b) if len(y)==4 and dayfirst4 else int(a)
    if m>12:m=int(b) if m==int(a) else int(a)
    return f"2026-{m:02d}"
r["m"]=r.date.map(lambda s:dt(s,True));r["m_us"]=r.date.map(lambda s:dt(s,False))
q=r[r.i=="House ?"];print("ambiguous 'House Blend' rows",len(q),q.p.value_counts(dropna=False).to_dict())
d=r.drop_duplicates().copy();print("missing price",d.p.isna().sum(),"neg qty",(d.qty<0).sum(),"comp",(d.notes=="comp").sum(),"refund?",(d.notes=="refund?").sum())
amb=q.p.isna().sum()
d.loc[(d.i=="House ?"),"i"]="House 5lb"
d["ch"]=d.c.isin(["Maple St","Dockside Diner","The Reading Room"]).map({True:"wholesale",False:"retail"})
fill=d.groupby(["i","ch"]).p.median();d["p2"]=[p if p==p else fill[(i,c)] for p,i,c in zip(d.p,d.i,d.ch)]
d["rev"]=d.qty*d.p2
print("filled revenue",d.rev[d.p.isna()].sum())
d.to_csv("sales_clean.csv",index=False)
def T(n,x):print(f"{n:45s}{x.rev.sum():10.2f}")
T("A: dedupe, fill, count comps",d);nc=d[d.notes!="comp"];T("B: A minus comps",nc)
T("C: B minus 'refund?' positive rows",nc[~((nc.notes=="refund?")&(nc.qty>0))]);T("D: A but drop missing price",d[d.p.notna()])
print(nc.groupby("c").rev.sum().sort_values());print(nc.pivot_table(index="i",columns="ch",values=["qty","rev"],aggfunc="sum"))
print(pd.DataFrame({"dayfirst":nc.groupby("m").rev.sum(),"us":nc.groupby("m_us").rev.sum()}))
print("rows whose month changes",(nc.m!=nc.m_us).sum())
h=nc[nc.i=="House 12oz"].groupby("ch").qty.sum();print(h)
print("House12 GP 6mo now",h.retail*7.6+h.wholesale*2.8,"after",h.retail*9.1+h.wholesale*2.8)
