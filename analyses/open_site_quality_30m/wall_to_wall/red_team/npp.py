# Public MODIS MOD17A3HGF v6.1 annual NPP (kg C m-2 yr-1), North America, 3 years, from Planetary Computer (open data, anonymous access)
import json,os,re,urllib.request as u,concurrent.futures as cf
O="rt3/extrap/npp/"; os.makedirs(O,exist_ok=True)
tok=json.load(u.urlopen("https://planetarycomputer.microsoft.com/api/sas/v1/token/modis-17A3HGF-061",timeout=30))["token"]
its={}
for y in (2017,2019,2021):
    body={"collections":["modis-17A3HGF-061"],"bbox":[-170,14,-50,75],"datetime":f"{y}-01-01/{y}-12-30","limit":250}
    url="https://planetarycomputer.microsoft.com/api/stac/v1/search"
    while url:
        d=json.load(u.urlopen(u.Request(url,json.dumps(body).encode(),{"Content-Type":"application/json"}),timeout=60))
        for f in d["features"]:
            m=re.match(r"(M[OY]D17A3HGF)\.A(\d{4})001\.(h\d\dv\d\d)",f["id"])
            if m and m[1].startswith("MOD") and int(m[2])==y: its[(y,m[3])]=[a["href"] for k,a in f["assets"].items() if k.lower().startswith("npp_500m") or k=="Npp_500m"][:1]
        n=[l for l in d.get("links",[]) if l["rel"]=="next"]; url=n[0]["href"] if n else None; body=n[0].get("body",body) if n else None
print(len(its),"tiles")
import urllib.parse as q
tok=json.load(u.urlopen("https://planetarycomputer.microsoft.com/api/sas/v1/sign?href="+q.quote([v[0] for v in its.values() if v][0],safe=""),timeout=30))["href"].split("?",1)[1]
def g(k):
    p=f"{O}{k[1]}_{k[0]}.tif"
    if not its[k]: return "none"
    if not os.path.exists(p):
        b=u.urlopen(its[k][0]+"?"+tok,timeout=120).read(); open(p+".t","wb").write(b); os.rename(p+".t",p)
    return "ok"
with cf.ThreadPoolExecutor(8) as ex: r=list(ex.map(g,its))
print({x:r.count(x) for x in set(r)}, sum(os.path.getsize(O+f) for f in os.listdir(O))/1e6,"MB")
