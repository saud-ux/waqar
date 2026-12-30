"""Adhkar from the tagged PDF books. Their Arabic text layer damages a few glyphs (shadda, lam-alif, final ya) and the order of ligatures,
so the Arabic is compared by its letters without those glyphs: every other letter must be there, the same number of times."""
import collections
from pdfbook import *
from match import *
DROP=set('اهذيىءئؤوآأإ')
def sig(s): return collections.Counter(c for c in ''.join(norm(s)) if c not in DROP)
def fz(c): return frozenset(c.items())
def units(l):
    U=[]; ch=0; head=''; intro=[]; P=paras(l); u=None
    for p in P:
        if p['kind'][0]=='H' and not p['ar']:
            m=re.match(r'\s*(\d+)\s*[.\-]',p['t']); ch=int(m.group(1)) if m else ch; intro=[]; u=None; continue
        if p['ar']:
            if u is not None and not u['tr']: u['ar'].append(p['t']); continue
            u=dict(ch=ch,ar=[p['t']],tr=[],intro=intro,n=p['n']); U.append(u); intro=[]
        elif u is not None: u['tr'].append(p['t'])
        else: intro.append(p['t'])
    return U
def meaning(u,ref):
    """the paragraphs after the Arabic that are not its letters written in another alphabet"""
    out=[]
    for t in u['tr']:
        a,b=sameness(ref,t)
        if a>=.62 and b>=.6 or a>=.75: continue
        out.append(t)
    return out
def find(l,todo,ref12306,chapter,tol=.15):
    """{app id: [(…, unit, n units)]}: the Arabic has no letter that the dhikr lacks, it lacks at most the letters the PDF loses
    in ligatures, and it stands in the same chapter of the book (its number is the one the app keeps)"""
    U=units(l); C=[]
    for i in range(len(U)):
        c=collections.Counter()
        for n in range(1,5):
            if i+n>len(U) or U[i+n-1]['ch']!=U[i]['ch']: break
            c=c+sig(' '.join(U[i+n-1]['ar'])); C.append((i,n,c,U[i]['ch']))
    got={}; near={}
    for it in todo:
        core,note,eve=app_split(it['ar']); app=re.sub(r'\[\s*وإذا أمسى قال[^\]]*\]',' ',it['ar'])
        T=[('core',sig(core)),('app',sig(app))]+[('book',sig(x)) for x in ref12306.get(it['id'],[])]
        R=[]; near[it['id']]=[]
        for k,s in T:
            tot=sum(s.values())
            for i,n,c,ch in C:
                if chapter.get(it['id']) and ch!=chapter.get(it['id']): continue          # adhkar that the app has from elsewhere: any chapter
                extra=sum((c-s).values()); lack=sum((s-c).values())
                if extra<=0 and lack<=max(1,tol*tot): R.append((lack,n,k,i,extra))
                elif extra+lack<=max(4,.3*tot): near[it['id']].append((extra+lack,n,k,i,extra))
        R.sort(key=lambda x:(x[0],x[1]))
        if R: got[it['id']]=R
        near[it['id']].sort()
    return got,U,near
