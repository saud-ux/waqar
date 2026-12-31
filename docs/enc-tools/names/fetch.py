"""Polite, cached downloads (max 4 at once, 3 tries). Used by build_names.py."""
import os,time,hashlib,urllib.request,urllib.error
from concurrent.futures import ThreadPoolExecutor
HERE=os.path.dirname(os.path.abspath(__file__)); CACHE=os.path.join(HERE,'work','cache')
os.makedirs(CACHE,exist_ok=True)
def path(url): return os.path.join(CACHE,hashlib.sha1(url.encode()).hexdigest()+'.txt')
def get(url):
    p=path(url)
    if os.path.exists(p): return open(p,encoding='utf-8',newline='').read()
    err=None
    for i in range(3):
        try:
            r=urllib.request.Request(url,headers={'User-Agent':'Mozilla/5.0 (compatible; content-sync/1.0)'})
            with urllib.request.urlopen(r,timeout=60) as f: t=f.read().decode('utf-8')
            tmp=p+'.part'
            with open(tmp,'w',encoding='utf-8',newline='') as f: f.write(t)
            os.replace(tmp,p); time.sleep(0.3); return t
        except Exception as e:
            err=e; time.sleep(2*(3**i))
    raise RuntimeError(f'{url}: {err}')
def many(urls):
    with ThreadPoolExecutor(4) as ex: return dict(zip(urls,ex.map(get,urls)))
