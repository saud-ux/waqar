#!/usr/bin/env python3
"""Builds adhkar/<language>-<version>.json.gz, index-adhkar.json, COVERAGE.md from the cached IslamHouse books.
  python3 fetch_books.py [--refresh]   download (or refresh) the sources
  python3 fetch_meta.py                titles and page links (run again after the build if a new book or language came in)
  python3 verify.py                    checks the files against the app and the raw cache
  python3 build_adhkar.py [YYYY-MM-DD] build; the date is the version (default: today)
Rule: a translation is used only if its Arabic phrase has the same words as the app's dhikr."""
import sys,os,datetime,hashlib,zlib,struct
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from match import *
from pdfselect import select,PDF
DATE=sys.argv[1] if len(sys.argv)>1 else datetime.date.today().isoformat()
OUT=os.path.join(HERE,'out'); LOW=os.path.join(HERE,'below-30-percent'); LIMIT=.30
# The book the app itself takes its adhkar from (Hisn al-Muslim) first, newest edition first; then the others, newest first.
API=[12306,819,304,44,12290,12299,1170,784,1159,772,230,19]
WEB={'tr':861,'it':2829400,'kk':2778524,'mg':2823115}
BOOKS=json.load(open(os.path.join(HERE,'books-meta.json'),encoding='utf-8'))       # titles, page links, languages
REJECT={tuple(x[:3]):x[3] for x in json.load(open(os.path.join(HERE,'rejected-by-hand.json'),encoding='utf-8'))}  # (book, language|*, app id): reason
REP={'tr':r'\b(kere|defa)\b','it':r'\bvolt[ae]\b','kk':r'\bрет\b','mg':r'\bin-?'}
PDFLOG=[]
HISN={12306,819,304,44,861,2829400,2778524}
def hisn(i):                                # number of the dhikr in Hisn al-Muslim; plain بسم الله (pain) uses item 12
    m=re.search(r'_H(\d+)',i); return 12 if i.endswith('PAIN_H243_1') else int(m.group(1)) if m else None
LEAD=re.compile(r'^\s*\d+\s*[.\-–)]\s*'); NUM2=re.compile(r'^\s*\(?\d+\s*[-–.]\s*(?:\(\s*\d+\s*\)\s*|(?=\(\())'); BULLET=re.compile(r'^\s*[-–•]\s+')
def lead(t,ar,h=None):                             # the item's number or bullet in the book is not part of the text
    m=NUM2.match(digits(t))
    if m: t=t[m.end():]
    if h:
        m=re.match(r'^\s*(?:\(\d+\)\s*-\s*)?%d\s*[-–]?\s*(?!\d)'%h,digits(t))
        if m: t=t[m.end():]
    if LEAD.match(digits(ar)): t=t[LEAD.match(digits(t)).end():] if LEAD.match(digits(t)) else t
    return BULLET.sub('',t)
def qref(q): return ','.join(f"{x['surah']}:{x['fromAyah']}"+(f"-{x['toAyah']}" if x['toAyah']!=x['fromAyah'] else '') for x in q)
BAD_TITLE={(819,'ml')}                       # the page prints this title in a broken old font
def title(b,l,x):
    t=(x['titles'].get(l) if (b,l) not in BAD_TITLE else None) or api_title(b,l) or x['title']
    return re.split(r'\[\d+\]|\n',t.strip('\u202b\u202c\u200b '))[0].strip()
def api_title(b,l):
    f=f'{HERE}/cache/{b}-p1.json'
    if not os.path.exists(f): return None
    for r in json.load(open(f,encoding='utf-8'))['data']:
        if r['tag']=='h1' and isinstance(r['transes'],dict) and r['transes'].get(l): return r['transes'][l].strip().strip('\u200b')
def pack(o):
    d=json.dumps(o,ensure_ascii=False,separators=(',',':')).encode()
    c=zlib.compressobj(9,zlib.DEFLATED,-15); b=c.compress(d)+c.flush()
    return b'\x1f\x8b\x08\0\0\0\0\0\0\xff'+b+struct.pack('<II',zlib.crc32(d),len(d)&0xffffffff)
def build():
    items=app_items(); quran={i['id']:qref(i['q']) for i in items if i['q'] and i['id'] not in QURAN_ONLY_EXCEPT}
    todo=[i for i in items if i['id'] not in quran]; got=collections.defaultdict(dict); rejected=[]; srcs=[]
    for b in API:
        rows,rej,_=api_book(b); rejected+=rej; srcs.append((b,rows))
    for l,b in WEB.items(): srcs.insert(2,(b,web_book(f'{HERE}/web/{l}-{b}.html',l)))
    # the newest Hisn al-Muslim of id, ru, tr, de exists only as a PDF: it comes first there
    ref={}; R0=next(rows for b,rows in srcs if b==12306); idx,P=candidates(R0)
    for it in todo:
        core,note,_=app_split(it['ar']); g=sorted((x for x in idx.get(key(core),[]) if note_ok(it,note,x)),key=lambda x:(x[0]['note']!=note,len(x)))
        if g: ref[it['id']]=[' '.join(r['ar'] for r in g[0])]
    chapter={e['id']:(e['source'].get('chapterNumber') or 0) for e in json.load(open(APP,encoding='utf-8'))['entries']}
    for l,(b,res) in select(todo,ref,chapter,PDFLOG).items(): got[l].update(res)
    for b,rows in srcs:
        idx,P=candidates(rows)
        pos={id(r):n for n,r in enumerate(P)}; anchor={}
        if b in HISN:                       # where item n of Hisn al-Muslim stands in this edition (items found in one place only)
            for it in todo:
                h=hisn(it['id']); c=app_split(it['ar'])[0]; g=[x for x in idx.get(key(c),[]) if len(x)==1]
                if h and len(g)==1: anchor[h]=pos[id(g[0][0])]
        def far(it,x):
            h=hisn(it['id'])
            if not h or not anchor: return 0
            lo=max([a for a in anchor if a<=h],default=None); hi=min([a for a in anchor if a>=h],default=None)
            p=pos[id(x[0])]; lo=anchor[lo] if lo else 0; hi=anchor[hi] if hi else len(P)
            return 0 if lo<=p<=hi else min(abs(p-lo),abs(p-hi))
        for it in todo:
            core,note,eves=app_split(it['ar'])
            g=[x for x in idx.get(key(core),[]) if note_ok(it,note,x)]
            # same count note first, then the shortest join, then the place in the book, then the best agreement of the vowel signs
            g.sort(key=lambda x:(x[0]['note']!=note,len(x),far(it,x),-difflib.SequenceMatcher(None,it['ar'],' '.join(r['ar'] for r in x),autojunk=False).ratio()))
            for x in g:
                for l in set.intersection(*[set(r['t']) for r in x]):
                    if it['id'] in got[l]: continue
                    if (str(b),l,it['id']) in REJECT or (str(b),'*',it['id']) in REJECT or (str(b),l,'*') in REJECT: continue
                    t=' '.join(lead(r['t'][l],r['ar'],hisn(it['id'])) for r in x)
                    if l in REP and b==WEB.get(l) and not x[0]['note'] and re.search(REP[l],t,re.I) and it['c']==1 and not note: rejected.append((b,x[0]['id'],l,it['id']+': the translation has a count, the app has none')); continue
                    e=dict(text=t,b=b,rows=[r['id'] for r in x],ar=' '.join(r['ar'] for r in x),note=x[0]['note'],eve=x[0]['eve'])
                    ns=[]                                          # the book's own notes for the evening
                    for ev in eves:
                        for r in x:
                            for n,f in r['foot'].items():
                                if key(' '.join(norm(f)))==key(ev) and r['tfoot'].get(l,{}).get(n): ns.append(drop_marks(r['tfoot'][l][n]))
                        if not ns:                                 # one note of the app = two footnotes of the book
                            for r in x:
                                F=[(n,key(' '.join(norm(f)))) for n,f in r['foot'].items()]
                                for (n1,f1),(n2,f2) in zip(F,F[1:]):
                                    if f2.startswith('واذاامسيقال') and f1+f2[len('واذاامسيقال'):]==key(ev) and all(r['tfoot'].get(l,{}).get(n) for n in(n1,n2)): ns+=[drop_marks(r['tfoot'][l][n]) for n in(n1,n2)]
                    if ns: e['notes']=ns
                    got[l][it['id']]=e
    return items,quran,todo,got,rejected,srcs
def main():
    items,quran,todo,got,rejected,srcs=build(); N=len(todo)
    for d in(OUT,LOW):
        os.makedirs(d,exist_ok=True)
        for f in os.listdir(d): os.remove(os.path.join(d,f))
    json.dump(sorted({(l,e['b']) for l,d in got.items() for e in d.values()}),open(os.path.join(HERE,'needed-books.json'),'w'))  # for fetch_meta.py
    index=[]; table=[]
    for l in sorted(got,key=lambda l:(-len(got[l]),l)):
        if not got[l]: continue
        m=BOOKS['languages'][l]; ids=[]; its={}; notes=0
        for i in items:
            if i['id'] in quran: its[i['id']]={'quran':quran[i['id']]}; continue
            e=got[l].get(i['id'])
            if not e: continue
            if e['b'] not in ids: ids.append(e['b'])
            its[i['id']]={'text':e['text'],'book':ids.index(e['b'])}
            if e.get('notes'): its[i['id']]['notes']=e['notes']; notes+=1
        bk=[]
        for b in ids:
            x=BOOKS['books'][str(b)]; bk.append({'id':b,'title':title(b,l,x),'version':x['version'],'source':'IslamHouse.com','url':x['urls'].get(l) or x['url']})
        low=len(got[l])<LIMIT*N; f=f'{l}-{DATE}.json.gz'; z=pack({'language':l,'dir':m['dir'],'books':bk,'items':its})
        open(os.path.join(LOW if low else OUT,f),'wb').write(z)
        table.append((l,m,len(got[l]),low,bk,notes))
        if not low: index.append({'id':f'adhkar_{l}','language':l,'native':m['native'],'english':m['english'],'dir':m['dir'],'title':bk[0]['title'],'version':DATE,'lastUpdate':DATE,'publisher':'IslamHouse.com','source':'IslamHouse.com','url':bk[0]['url'],'file':'adhkar/'+f,'bytes':len(z),'sha256':hashlib.sha256(z).hexdigest(),'default':True,'covered':len(got[l]),'total':N})
    json.dump({'format':1,'made':DATE,'adhkar':index},open(os.path.join(HERE,'index-adhkar.json'),'w',encoding='utf-8'),ensure_ascii=False,indent=1)
    return items,quran,todo,got,rejected,srcs,table
if __name__=='__main__':
    import report; report.write(DATE,*main())
