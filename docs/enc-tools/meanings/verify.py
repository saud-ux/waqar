import json,gzip,re,collections,hashlib
O='/tmp/claude-0/s/090231742991/scratchpad/enc16/meanings/out/'
app=json.load(open('/home/user/waqar/progressive/phase-08/WaqarXcodeStarter/App/Resources/Meanings/quran_meanings_en.json'))
I=json.load(open(O+'index-meanings.json'))+json.load(open(O+'index-tafsirs.json'))
L=lambda i:json.loads(gzip.decompress(open(O+i['file'],'rb').read()))
print('list order/keys equal app:',list(L(I[0])),list(app)==list(L(next(i for i in I if i['id']=='english_rwwad'))))
for i in I:
    d=L(i);
    if i['id']=='english_rwwad': print('english equal app text:',d['suras']==app['suras'],[k for k in app if k!='suras' and app[k]!=d[k]])
    f=collections.Counter();ex={}
    for s,x in enumerate(d['suras']):
        for a,v in enumerate(x):
            t=v[0];n=v[1] if len(v)>1 else ''
            mt=set(re.findall(r'\[\s*(\d+|\*+)\s*\]',t));mn=set(re.findall(r'\[\s*(\d+|\*+)\s*\]',n))
            def h(k): f[k]+=1;ex.setdefault(k,f'{s+1}:{a+1}')
            if mt and not n: h('marker,no note')
            if n and not mt: h('note,no marker')
            if mt and n and not mt<=mn: h('marker not in note')
            if re.search(r'<[a-zA-Z/][^>]*>',t+n): h('html tag')
            if re.search(r'&(#\d+|[a-z]+);',t+n): h('entity')
            if '\\' in t+n: h('backslash')
            if '\ufffd' in t+n: h('U+FFFD')
            if re.search(r'[\x00-\x08\x0b-\x1f]',t+n): h('control')
    if f: print(i['id'],dict(f),ex)
print('lang|def|key|ver|date|dir|publisher|bytes')
import datetime
for i in I: print(i['language'],'*' if i['default'] else ' ',i['id'],i['version'],datetime.datetime.fromtimestamp(i['lastUpdate'],datetime.UTC).date(),i['dir'],i['native'],'/',i['english'],'|',i['publisher'],'|',i['bytes'],sep=' ')
b=sorted(i['bytes'] for i in I);print(sum(b),b[-1],b[len(b)//2]);D=[i for i in I if i['default']];print('defaults',len(D),sum(i['bytes'] for i in D));print(sorted(((i['bytes'],i['id']) for i in I))[-4:]); print([ (i['id'],i['bytes']) for i in I[-3:]])
# verses far shorter or longer than the same verse in the other translations, and verses equal to the verse before them
import statistics
T={i['id']:[v[0].strip() for s in L(i)['suras'] for v in s] for i in I if i['id'] not in('arabic_saadi',)}
ref=[(s+1,a+1) for s,x in enumerate(L(I[0])['suras']) for a in range(len(x))]
tot={k:sum(map(len,t)) for k,t in T.items()}
med=[statistics.median(len(T[k][i])/tot[k] for k in T) for i in range(6236)]
print('OUTLIERS')
for k,t in T.items():
    o=[]
    for i in range(6236):
        q=len(t[i])/tot[k]/med[i]
        if q<.22 or (len(t[i])>60 and i and t[i]==t[i-1]): o.append((ref[i],round(q,2),t[i][:70]))
    if o: print(k,len(o),o[:60])
# the shipped words against every API answer in the cache
import glob
C='/tmp/claude-0/s/090231742991/scratchpad/enc16/meanings/cache/text/'
norm=lambda t:re.sub(r'\s+',' ',re.sub(r'</?b>','',re.sub(r'<br ?/?>',' ',t or '')).replace('&nbsp;',' ')).strip()
n=bad=0
for i in I:
    d=L(i)['suras']
    for p in glob.glob(C+i['id']+'-'+i['version']+'-*/api/*.json'):
        for x in json.load(open(p))['result']:
            v=d[int(x['sura'])-1][int(x['aya'])-1];n+=1
            if [norm(x['translation']),norm(x['footnotes'])]!=[norm(v[0]),norm(v[1] if len(v)>1 else '')]: bad+=1;print('DIFF',i['id'],x['sura'],x['aya'])
print('API COMPARISON',n,'verses, different words:',bad)
