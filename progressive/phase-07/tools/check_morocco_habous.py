#!/usr/bin/env python3
"""D147: check WAQAR's Morocco rules against the Ministry of Habous's published tables.

Mirrors App/Services/WaqarAdhanSwiftAdapter.swift (moroccoTimes) with adhanpy (a port of Adhan).
Needs, in one working folder (pass it as the only argument):
  pylib/adhanpy      pip install --target pylib adhanpy==1.0.5
  geo/MA.txt         unzip https://download.geonames.org/export/dump/MA.zip
  habous/horaires-YYYY-MM.js   https://www.habous.gov.ma/data/horaires-YYYY-MM.js
Prints, per prayer, how many days match the table and that none is on the unsafe side
(earlier than the table; for sunrise, later). Result on 2026-10 and 2026-11 (2501 days):
Fajr/Dhuhr/Asr/Isha 0..+1 min, Maghrib 0..+3, sunrise -3..0 (one day +1 before the 102′ base).
"""
import sys, json, csv, re, collections, math, glob
D = sys.argv[1]
sys.path.insert(0, D + '/pylib')
from adhanpy.astronomy.SolarTime import SolarTime
from adhanpy.util.DateComponents import DateComponents
from adhanpy.data.Coordinates import Coordinates
def norm(s):
    s=re.sub('[ً-ْـ]','',s)
    for a,b in (('أ','ا'),('إ','ا'),('آ','ا'),('ة','ه'),('ى','ي')): s=s.replace(a,b)
    return s.strip()
best={}
for r in csv.reader(open(D+'/geo/MA.txt',encoding='utf-8'),delimiter='\t'):
    if r[6]!='P': continue
    pop=int(r[14] or 0); dem=int(r[16]) if r[16] not in ('','-9999') else 0
    for n in r[3].split(','):
        if re.search('[؀-ۿ]',n):
            k=norm(n)
            if k not in best or pop>best[k][2]: best[k]=(float(r[4]),float(r[5]),pop,r[2],dem)
cities=[]
for path in sorted(glob.glob(D + '/habous/horaires-*.js')):
    s=open(path).read(); m=path[-5:-3]; y=int(path[-10:-6])
    j=json.loads(s[s.index('push(')+5:s.rindex(')')])
    for v in j['villes']:
        g=best.get(norm(v['n']))
        if not g or g[2]<1000: continue
        cities.append((y,m,v,g))
cols=['fajr','sunrise','dhuhr','asr','maghrib','isha']
def declination(y,m,d):
    jd=367*y-(7*(y+(m+9)//12))//4+(275*m)//9+d+1721013.5+0.5   # noon
    n=jd-2451545.0
    g=math.radians((357.529+0.98560028*n)%360); q=(280.459+0.98564736*n)%360
    L=math.radians(q+1.915*math.sin(g)+0.020*math.sin(2*g)); e=math.radians(23.439-0.00000036*n)
    return math.asin(math.sin(e)*math.sin(L))
FAJR_S,DHUHR_S,ASR_S,ISHA_S=0,20,60,23
def shift(t,transit,after,lat,dec,dep):
    H=math.radians(abs(t-transit)*15)
    rate=0.25*math.cos(math.radians(lat))*math.cos(dec)*math.sin(H)
    dmin=min(max((dep-50)/60/rate,0),15) if rate>0 else 0
    return t+(dmin if after else -dmin)/60
stats=collections.defaultdict(collections.Counter); worst={}
for y,m,v,g in cities:
    lat,lon,elev=g[0],g[1],max(g[4],0)
    for day,row in enumerate(v['h'],1):
        st=SolarTime(DateComponents(y,int(m),day),Coordinates(lat,lon)); dec=declination(y,int(m),day)
        raw={'fajr':st.hour_angle(-19,False)+FAJR_S/3600,
             'sunrise':shift(st.sunrise,st.transit,False,lat,dec,102+1.48*math.sqrt(elev)),
             'dhuhr':st.transit+5/60+DHUHR_S/3600,
             'asr':st.afternoon(type('S',(),{'shadow_length':1.0})())+ASR_S/3600,
             'maghrib':shift(st.sunset,st.transit,True,lat,dec,110+1.28*math.sqrt(elev)),
             'isha':st.hour_angle(-17,True)+ISHA_S/3600}
        for c,off in zip(cols,row):
            h,mi=map(int,off.split(':')); d=math.floor(raw[c]*60+0.5)-(h*60+mi)
            stats[c][d]+=1
for c in cols:
    d=stats[c]; n=sum(d.values())
    unsafe=sum(v for k,v in d.items() if (k>0 if c=='sunrise' else k<0))
    print(f"{c:8s} n={n} exact={d[0]/n:6.1%} unsafe={unsafe/n:5.1%} dist={sorted(d.items())}")
