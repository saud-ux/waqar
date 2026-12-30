#!/usr/bin/env python3
"""Checks the built files against the app and against the raw cache, without using the matching code's results."""
import gzip,json,hashlib,os,re,glob,random,sys,unicodedata
H=os.path.dirname(os.path.abspath(__file__)); APP='/home/user/waqar/progressive/phase-04/Sources/WaqarAdhkarCore/Resources/waqar_adhkar_candidates_ar.json'
E={e['id']:e for e in json.load(open(APP))['entries']}; ix=json.load(open(H+'/index-adhkar.json'))['adhkar']; bad=0
raw={}
for f in glob.glob(H+'/cache/*-p*.json'):
    b=int(os.path.basename(f).split('-')[0])
    for r in json.load(open(f))['data']:
        for l,t in (r['transes'].items() if isinstance(r['transes'],dict) else []): raw.setdefault((b,l),[]).append(t or '')
import html
for f in glob.glob(H+'/web/??-*.html'):
    l,b=os.path.basename(f)[:-5].split('-'); raw[(int(b),l)]=[html.unescape(re.sub('<[^>]+>','',open(f).read()))]
for l,b in (('id',2846946),('ru',2846938),('tr',2846936)):
    t=[]; cut=None                                            # the page text of the PDF, independent of the paragraph code
    for ln in open(H+f'/files/{l}/struct.txt',encoding='utf-8',errors='replace'):
        q=ln.strip(); ind=len(ln)-len(ln.lstrip(' '))
        if q[:1]=='"': 
            if cut is None: t.append(q[1:-1])
        else:
            if cut is not None and ind<=cut: cut=None
            if cut is None and q.startswith('Link'): cut=ind
    raw[(b,l)]=[''.join(t)]
raw[(247027,'de')]=[''.join(x[3] for x in json.load(open(H+'/files/de/lines.json')) if x[2]=='T')]
sq=lambda s:''.join(c for c in s if c.isalpha() and c not in 'ﷺ□')
SQ={k:'|'.join(map(sq,v)) for k,v in raw.items()}
n=0; joined=0
for i in ix:
    p=H+'/out/'+i['file'].split('/')[1]; z=open(p,'rb').read(); d=json.loads(gzip.decompress(z))
    ok=len(z)==i['bytes'] and hashlib.sha256(z).hexdigest()==i['sha256'] and z[:10]==b'\x1f\x8b\x08\0\0\0\0\0\0\xff' and d['language']==i['language'] and set(d['items'])<=set(E)
    if not ok: bad+=1; print('BAD FILE',p)
    q=[k for k,v in d['items'].items() if 'quran' in v]
    if len(q)!=39: bad+=1; print('quran',i['language'],len(q))
    for k,v in d['items'].items():
        if 'quran' in v:
            if not all(re.fullmatch(r'\d+:\d+(-\d+)?',x) for x in v['quran'].split(',')): bad+=1; print('ref',v)
            continue
        b=d['books'][v['book']]['id']; n+=1
        for t in [v['text']]+v.get('notes',[]):
            if not t.strip() or t!=t.strip(): bad+=1; print('empty',k)
            if sq(t) not in SQ[(b,i['language'])]:
                joined+=1
                if '--v' in sys.argv: print('joined?',i['language'],b,k)
                x=sq(t); k2=0                                    # a join of neighbouring phrases: at most 8 pieces, each in the source
                while x and k2<9:
                    m=len(x)
                    lo,hi=0,len(x)
                    while lo<hi:
                        mid=(lo+hi+1)//2
                        if x[:mid] in SQ[(b,i['language'])]: lo=mid
                        else: hi=mid-1
                    if lo<3: k2=99; break
                    x=x[lo:]; k2+=1
                if x or k2>8: bad+=1; print('NOT IN SOURCE',i['language'],b,k,t[:80])
print('files',len(ix),'texts',n,'texts not contiguous in one source phrase',joined,'problems',bad)
