"""Matching of the app's adhkar with the phrases of the IslamHouse books: same words or nothing."""
import collections,difflib
from lib import *
APP='/home/user/waqar/progressive/phase-04/Sources/WaqarAdhkarCore/Resources/waqar_adhkar_candidates_ar.json'
PANEL='/home/user/waqar/docs/backend/panel-site/panel-data.json'
MUSHAF_SNAP='﴿'
def key(core): return core.replace(' ','')      # some old books lost a space between two words
# only for comparing: 43:13 (from the word the app starts at) - 43:14 in everyday spelling
V43='سبحان الذي سخر لنا هذا وما كنا له مقرنين وانا الي ربنا لمنقلبون'
QURAN_ONLY_EXCEPT={'TRAVEL_H207'}
def app_items():
    pan={a['id']:a for a in json.load(open(PANEL,encoding='utf-8'))['adhkar']}
    out=[]
    for e in json.load(open(APP,encoding='utf-8'))['entries']:
        segs=e['segments'] or []
        q=[s['quran'] for s in segs if s.get('quran')] or ([e['quranRef']] if e.get('quranRef') else [])
        txt=' '.join(s['text'] if s.get('text') else (V43 if e['id'] in QURAN_ONLY_EXCEPT else '') for s in segs) or (e['bodyAr'] or '')
        out.append(dict(id=e['id'],sec=pan[e['id']]['sec'],q=q,ar=txt,c=e['repeatCount'],panel=pan[e['id']]['t']))
    assert len(out)==162==len(pan)
    return out
def app_split(ar):
    """core words of the app's dhikr, its count note, its evening notes"""
    eves=[' '.join(norm(x)) for x in re.findall(r'\[\s*(وإذا أمسى قال[^\]]*)\]',ar)]
    a=re.sub(r'\[\s*وإذا أمسى قال[^\]]*\]',' ',ar)
    core,note,_=split_core(norm(a))
    return core,note,eves
# ---------------- is it only the Arabic (in Arabic or in other letters), without a meaning?
_C=dict(zip('بتطثسصشجحهخدضذزظغفقكلمنر','BTTSSSSJHHHDDZZZGFKKLMNR'))
_L={'B':'B','P':'B','T':'T','S':'S','C':'S','J':'J','G':'G','H':'H','X':'H','D':'D','Z':'Z','F':'F','K':'K','Q':'K','L':'L','M':'M','N':'N','R':'R'}
_two={'SH':'S','CH':'S','KH':'H','GH':'G','TH':'T','DH':'D','ZH':'Z','NG':'N','NN':'N','TT':'T','DD':'D','LL':'L','LLL':'L','RR':'R','SS':'S','TTA':'T','NNN':'N','NNNA':'N','DDH':'D','TTH':'T','JH':'J','BH':'B','PH':'F','HH':'H','DZ':'Z','TS':'S'}
def skel(s,arabic=False):
    if arabic: return ''.join(_C.get(c,'') for c in ''.join(norm(s)))
    out=''
    for c in unicodedata.normalize('NFKD',s):
        if '\u0600'<=c<='\u06ff': out+=_C.get(norm(c)[0] if norm(c) else '','') ; continue
        try: n=unicodedata.name(c)
        except ValueError: continue
        m=re.search(r'LETTER (?:SMALL |CAPITAL )?(?:LETTER )?([A-Z]+)$',n.replace('MODIFIER ','')) or re.search(r'LETTER ([A-Z]+)',n)
        if not m or 'VOWEL' in n: continue
        w=m.group(1).rstrip('AEIOUY') if len(m.group(1))>1 else m.group(1)
        w=w.lstrip('EAIOU') or w
        out+=_two.get(w) or _L.get(w[:1],'')
    return out
def lcs(a,b):
    p=[0]*(len(b)+1)
    for x in a:
        q=[0]
        for j,y in enumerate(b): q.append(p[j]+1 if x==y else max(p[j+1],q[j]))
        p=q
    return p[-1]
def sameness(ar,t):
    core=split_core(norm(ar))[0]; a=skel(core,True); b=skel(t)
    return lcs(a,b)/max(1,len(b)),lcs(a,b)/max(1,len(a))
# rows where the marks stand only before the footnotes; read by eye: the text before the first mark is the whole dhikr
ONCE_READ={(12306,2616320,'pt'),(12306,2616349,'pt')}
# ---------------- books of the API
def api_book(b):
    info=json.load(open(f'{HERE}/cache/{b}-info.json',encoding='utf-8')); rows=[]; rej=[]
    for p in range(1,info['meta']['total_pages']+1):
        f=f'{HERE}/cache/{b}-p{p}.json'
        if not os.path.exists(f): rej.append((b,f'page {p}','*','page answers error 500')); continue
        for r in json.load(open(f,encoding='utf-8'))['data']:
            tr=r['transes'] if isinstance(r['transes'],dict) else {}
            if r['type']=='footnote':
                m=re.match(r'\s*\[(\d+)\]\s*',digits(r['original_text']))
                if m and rows:
                    rows[-1]['foot'][m.group(1)]=r['original_text'][m.end():]
                    for l,t in tr.items():
                        k=re.match(r'\s*[\[(（]\s*(\d+)\s*[\])）]\s*',digits(t or ''))
                        if k and k.group(1)==m.group(1): rows[-1]['tfoot'][l][m.group(1)]=t[k.end():].strip()
                continue
            a,fn=cut_notes(r['original_text']); marks=[m.group(1) for m in MARK.finditer(digits(a))]
            row=dict(id=r['id'],type=r['type'],ar=a,foot=dict(fn or {}),tfoot=collections.defaultdict(dict),t={},marks=marks)
            for l,t in tr.items():
                if not t or not t.strip(): continue
                if l=='mk' or '(' in t and marks:            # some books print the marks as (12)
                    t2=digits(t)
                    if not MARK.search(t2) and all(f'({m})' in t2 for m in marks):
                        for m in marks: t=re.sub(r'\(%s\)'%m,'[%s]'%m,digits(t) if digits(t)!=t else t)
                if fn:
                    # the footnotes are the last part of the text: all the marks of the Arabic, in their order
                    d=digits(t); T=[m for m in MARK.finditer(d) if m.group(1) in marks]; st=None
                    for i in range(len(T)-1,-1,-1):
                        if T[i].group(1)!=marks[0]: continue
                        j=0
                        for m in T[i:]:
                            if j<len(marks) and m.group(1)==marks[j]: j+=1
                        if j==len(marks): st=i; break
                    endmark=not norm(a[list(MARK.finditer(digits(a)))[-1].end():])
                    if st is None or (len(T)-st==len(T) and not endmark): rej.append((b,r['id'],l,'footnotes cannot be separated')); continue
                    if st==0 and len(marks)>1 and (b,r['id'],l) not in ONCE_READ:
                        rej.append((b,r['id'],l,'the marks stand only once: body or footnotes?')); continue
                    x=t[:T[st].start()]; y={}; S=T[st:]
                    for i,m in enumerate(S):
                        if m.group(1) not in y: y[m.group(1)]=t[m.end():S[i+1].start() if i+1<len(S) else len(t)].strip()
                    row['tfoot'][l]=y; t=x
                row['t'][l]=drop_marks(t,marks)
            rows.append(row)
    return rows,rej,info['data']
# ---------------- books of the web reader
ENUM=re.compile(r'^\s*\d+\s*[.\-]\s*(?:\(\d+/\d+\)\s*)?')       # "77- (24/3)": the number of the item in the book
def web_book(f,l):
    h=open(f,encoding='utf-8').read(); rows=[]; cur=None
    for t,a,x in re.findall(r'<(p|h\d|li)([^>]*)>(.*?)</\1>',h,re.S):
        x=re.sub(r'<a [^>]*class="fnote"[^>]*>.*?</a>','',x,flags=re.S)
        s=re.sub(r'\s+',' ',html.unescape(re.sub('<[^>]+>','',x))).strip()
        if not s: continue
        arab=len(re.findall('[\u0621-\u064a]',s))>0.6*len(re.findall(r'[^\W\d_]',s) or [1]) if re.findall(r'[^\W\d_]',s) else False
        i=(re.search(r'id="(\w+)"',a) or [0,''])[1]
        if arab and t=='p' and s:
            if cur is None or cur['parts']: cur=dict(id=i,type='paragraph',ar=s,foot={},tfoot=collections.defaultdict(dict),t={},marks=[],parts=[]); rows.append(cur)
            else: cur['ar']+=' '+s
        elif t!='p': cur=None
        elif cur is not None and not (l=='kk' and re.match(r'\s*\d+\.',s)): cur['parts'].append(s)
        else: cur=None
    for r in rows:
        p=r['parts']; x=None
        if l in ('tr','mg') and len(p)==1: x=p[0]
        elif l=='it' and len(p)==2 and p[0].startswith('Quando Allāh'): x=' '.join(p)   # item 179: two sentences, both meaning
        elif l=='it' and len(p)==2: x=p[1]                          # Arabic, letters, meaning
        elif l=='kk' and p and p[0].startswith('Аудармасы:') and len(p)==1: x=p[0][len('Аудармасы:'):].strip()
        if x: r['t']={l:drop_marks(ENUM.sub('',x))}
    return rows
def candidates(rows):
    """source phrases and joins of up to 4 neighbouring phrases, by their core words"""
    idx=collections.defaultdict(list)
    P=[r for r in rows if r['type']!='footnote']
    for r in P: r['core'],r['note'],r['eve']=split_core(norm(r['ar'])) if norm(r['ar']) else ('','','')
    for i,r in enumerate(P):
        if r['core']: idx[key(r['core'])].append((r,))
        s=norm(r['ar'])
        for n in range(2,5):
            g=P[i:i+n]
            if len(g)<n or any(x['type']!='paragraph' or not x['core'] for x in g): break
            s=' '.join(norm(' '.join(x['ar'] for x in g))); c,_,_=split_core(s.split()); idx[key(c)].append(tuple(g))
    return idx,P
def note_ok(it,anote,g):
    notes=[(r['note'],r['eve']) for r in g if r['note'] or r['eve']]
    if not notes: return True
    if len(g)>1: return False
    note,eve=notes[0]; day=it['sec'] in('morning','evening')
    if eve and not day: return False
    if not note: return True
    if note==anote: return True
    n=count(note); m=count(anote) if anote else None
    if n is not None and n not in (it['c'],m): return False
    timed=re.search('اصبح|امسي|يصبح|يمسي|اليوم|الصباح|صلاه|الكسل',note)
    if timed and not day: return False
    if timed and anote and set(note.split())-set(anote.split())-set('في الصباح او المساء فيهما جميعا'.split()): return False
    if timed and not anote: return False
    return True
