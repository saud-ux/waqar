#!/usr/bin/env python3
"""Download the source books from the IslamHouse content API into cache/ (read-only site, polite, resumable).
Usage: python3 fetch_books.py [--refresh]"""
import json,os,sys,time,urllib.request
HERE=os.path.dirname(os.path.abspath(__file__)); C=os.path.join(HERE,'cache'); os.makedirs(C,exist_ok=True)
API='https://cnt.islamhouse.com/api/v1/'
BOOKS=[12306,819,12290,1170,44,304,19,12299,784,817,1159,12260,1185,824,772,12264,1180,12261,1164,12259,197,236,160,230,794,799]
REFRESH='--refresh' in sys.argv
def get(path,name,must=True):
    p=os.path.join(C,name)
    if os.path.exists(p) and not REFRESH: return json.load(open(p,encoding='utf-8'))
    for t in range(4):
        try:
            r=urllib.request.Request(API+path,headers={'User-Agent':'Mozilla/5.0','Accept':'application/json'})
            d=json.load(urllib.request.urlopen(r,timeout=90)); break
        except Exception as e:
            print('retry',path,e,flush=True)
            if t==3:
                if must: raise
                print('MISSING',path,flush=True); return None
            time.sleep(3*2**t)
    json.dump(d,open(p+'.tmp','w',encoding='utf-8'),ensure_ascii=False); os.replace(p+'.tmp',p)
    time.sleep(0.4); return d
get('books/list-books?locale=ar','list.json')
for b in BOOKS:
    i=get(f'books/book-info/{b}?locale=ar',f'{b}-info.json')
    langs=','.join(sorted(l for l in i['data']['languages'] if l!='ar')); n=i['meta']['total_pages']
    print(b,i['data']['title'],n,langs,flush=True)
    for p in range(1,n+1): get(f'books/page-data/{b}?page_number={p}&transes={langs}',f'{b}-p{p}.json',False)
# Books that exist as web pages of IslamHouse.com's own reader (Arabic paragraph, then its translation)
WEB={'tr':861,'it':2829400,'kk':2778524,'vi':193987,'tl':1091,'mg':2823115,'ru':226324}
W=os.path.join(HERE,'web'); os.makedirs(W,exist_ok=True)
import re,urllib.parse,html as H
def page(u):
    for t in range(4):
        try: return urllib.request.urlopen(urllib.request.Request(u,headers={'User-Agent':'Mozilla/5.0'}),timeout=90).read().decode('utf8','replace')
        except Exception as e:
            print('retry',u,e,flush=True); time.sleep(3*2**t)
    raise SystemExit('cannot read '+u)
for l,i in WEB.items():
    p=os.path.join(W,f'{l}-{i}.html')
    if os.path.exists(p) and not REFRESH: continue
    lst=os.path.join(W,'lists',l+'.html')
    h=open(lst).read() if os.path.exists(lst) else page('https://islamhouse.com/read/'+l)
    u=H.unescape(re.search(r'https://islamhouse.com/read/%s/[^"]*-%d(?=")'%(l,i),h).group(0))
    open(p,'w',encoding='utf-8').write(page('https://islamhouse.com'+urllib.parse.quote(urllib.parse.unquote(u[22:])))); print('web',l,i,flush=True); time.sleep(.5)
# Hisn al-Muslim of these languages: only as PDF (then: pdfinfo -struct-text; depdf.py for the German one)
import subprocess
PDFS={'id':'id/ih_books/single/risala_id_hisnul_muslim.pdf','ru':'ru/ih_books/single/risala_ru-hisnul_muslim.pdf','tr':'tr/ih_books/single/risala_tr-hisnul_muslim.pdf','de':'de/ih_books/single/de_Hisnul_ElMuslim.pdf'}
for l,u in PDFS.items():
    d=os.path.join(HERE,'files',l); os.makedirs(d,exist_ok=True); f=os.path.join(d,'hisn.pdf')
    if REFRESH or not os.path.exists(f):
        r=urllib.request.Request('https://d1.islamhouse.com/data/'+u,headers={'User-Agent':'Mozilla/5.0'}); open(f,'wb').write(urllib.request.urlopen(r,timeout=180).read()); time.sleep(.5)
    if l!='de' and (REFRESH or not os.path.exists(d+'/struct.txt')): open(d+'/struct.txt','wb').write(subprocess.run(['pdfinfo','-struct-text',f],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL).stdout)
    if l=='de' and (REFRESH or not os.path.exists(d+'/lines.json')): subprocess.run([sys.executable,'-I',os.path.join(HERE,'depdf.py')])
print('done')
