"""Books that IslamHouse.com publishes only as a tagged PDF: the paragraphs come from the PDF's own structure
(pdfinfo -struct-text), so there are no page headers, footnotes stand apart, and lines join as the author wrote them."""
import re,os
HERE=os.path.dirname(os.path.abspath(__file__))
AR=re.compile('[\u0600-\u06ff\ufb50-\ufdff\ufe70-\ufeff]'); LET=re.compile(r'[^\W\d_]')
def paras(l):
    out=[]; stack=[]; note=None; cur=None; notes={}
    for ln in open(f'{HERE}/files/{l}/struct.txt',encoding='utf-8',errors='replace').read().split('\n'):
        s=ln.lstrip(' '); ind=len(ln)-len(s)
        if not s: continue
        if s[0]=='"' and s[-1]=='"' and len(s)>1:
            t=s[1:-1]
            if cur is None: continue
            if any(k in('Note','Link','Reference','Artifact') for i,k in stack): cur['cut']+=t; continue
            cur['runs'].append(t); continue
        while stack and stack[-1][0]>=ind: stack.pop()
        k=re.match(r'([A-Za-z0-9]+)',s); k=k.group(1) if k else '?'
        innote=any(x=='Note' for i,x in stack)
        stack.append((ind,k))
        if '(block)' in s and not innote and k in('P','H1','H2','H3','H4','H5','H6','LBody','LI','Lbl','TD','H'):
            cur=dict(kind=k,runs=[],cut='',n=len(out)); out.append(cur)
    for p in out:
        a=''.join(t[::-1] if AR.search(t) else t for t in p['runs']); p['raw']=a
        L=LET.findall(''.join(p['runs'])); p['ar']=bool(L) and sum(bool(AR.match(c)) for c in L)>.6*len(L)
        p['t']=re.sub(r'\s+',' ',''.join(p['runs'])).strip()
        if p['ar']: p['t']=re.sub(r'\s+',' ',a).strip()
    return [p for p in out if p['t']]
