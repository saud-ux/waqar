"""The German Hisn (IslamHouse page 247027) is a PDF without structure: the fonts tell its parts apart, and every item carries
the number of Hisn al-Muslim: "(23)-2 …". Result: files/de/lines.json, then items()."""
import collections,re,json,os
HERE=os.path.dirname(os.path.abspath(__file__))
TR=('TTE13833F0t00','TTE1241098t00','TTE13B8418t00','TTE12A1358t00'); LT=('TTE14F0360t00','TTE17C4F88t00'); SYM='TTE168A080t00'
def run():
    import pdfplumber
    pdf=pdfplumber.open(HERE+'/files/de/hisn.pdf'); L=[]
    for pn,p in enumerate(pdf.pages,1):
        big=sorted((c for c in p.chars if c['size']>=9.5 and c['text'].strip()),key=lambda c:c['bottom']); small=[c for c in p.chars if c['size']<9.5 and c['text'].strip()]
        rows=[]
        for c in big:
            if rows and c['bottom']-rows[-1][0]<=3.5: rows[-1][1].append(c)
            else: rows.append([c['bottom'],[c]])
        sp=[c for c in p.chars if c['size']>=9.5 and not c['text'].strip()]
        for y,r in rows:
            r=r+[c for c in sp if abs(c['bottom']-y)<=3.5]; r.sort(key=lambda c:(c['x0'],c['text']==' '))
            f=lambda c:c['fontname'].split('+')[-1]
            n=collections.Counter('T' if f(c) in TR else 'L' if f(c) in LT else 'S' if f(c)==SYM else 'o' for c in r if c['text'].strip())
            k=max(('T','L','o'),key=lambda k:n[k]); k='T' if n['T']>=2 and n['T']>=.4*(n['T']+n['L']+n['o']) else k
            s=''; last=px=None; pt=''
            for c in r:
                t=c['text']
                if last is not None and abs(c['x0']-px)<.7 and t==pt: continue
                gap=last is not None and c['x0']-last>1.6
                if gap and any(abs(q['x0']-last)<4 and -2<y-q['bottom']<9 for q in small) and not (t.isalnum() or t in '(['): gap=False   # a footnote mark stood there
                if gap and not s.endswith(' ') and t!=' ': s+=' '
                if f(c)==SYM: t='\u25a1' if t.strip() else t
                elif t.startswith('(cid'): t="'" if f(c) in LT else ''
                elif k=='T' and t.isalpha() and f(c) not in TR and 'Times' not in f(c) and 'Helv' not in f(c): print('other font',pn,f(c),t)
                s+=t; last=c['x1']; px=c['x0']; pt=c['text']
            s=re.sub(' +',' ',s).strip(); s=re.sub('\u25a1+','\u25a1',s)
            if s: L.append((pn,round(y),k,s))
    json.dump(L,open(HERE+'/files/de/lines.json','w'),ensure_ascii=False)
M=dict(zip('ª¨¦¤®°²¢¶','DHHJSDTTG'))
def join(lines):
    s=''
    for x in lines: s+=x if not s or s.endswith('-') else ' '+x
    return re.sub(r'\s+',' ',s).strip()
def items():
    """{number: [[transliteration, German text] …]} the blocks of each item in their order"""
    L=json.load(open(HERE+'/files/de/lines.json')); I={}; cur=None; lat=[]; prev='';
    for pn,y,k,s in L:
        if k=='L':
            if prev!='L': lat=[]
            lat.append(s)
        elif k=='T' and not re.fullmatch(r'\d+\.?',s):
            m=re.match(r'\((\d+)\)\s*-?\s*(\d*)\s*',s)
            if m: cur=I.setdefault(int(m.group(1)),[]); cur.append([' '.join(lat),[s[m.end():]],pn]); lat=[]
            elif cur is not None:
                if prev=='T': cur[-1][1].append(s)
                else: cur.append([' '.join(lat),[s],pn]); lat=[]
        elif re.fullmatch(r'[\d\s.]*',s) and len(s)<8: continue              # page number
        elif k=='o' and re.match(r'\d+\.\s*[A-Z]',s): cur=None               # heading
        prev=k
    return {n:[(a,join(b),p) for a,b,p in v] for n,v in I.items()}
if __name__=='__main__': run()
