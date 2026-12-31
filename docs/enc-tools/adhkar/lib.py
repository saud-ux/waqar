import re,unicodedata,json,os,glob,html
HERE=os.path.dirname(os.path.abspath(__file__))
def digits(s): return ''.join(str(unicodedata.digit(c)) if ord(c)>127 and unicodedata.category(c)=='Nd' else c for c in s)
MARK=re.compile(r'\s*(?:\(\s*)?\[\s*(\d+)\s*\.?\s*\](?:\s*\))?')
# ---------- comparing Arabic (never used for what is written out)
def norm(s):
    s=s.replace('ﷺ',' صلى الله عليه وسلم ').replace('ﷲ','الله')
    s=unicodedata.normalize('NFKC',s)
    s=re.sub('[\u064b-\u065f\u0670\u0610-\u061a\u06d6-\u06ed\u0640\u200c-\u200f\u202a-\u202e\u2060-\u206f\ufeff]','',s)
    s=re.sub('[أإآٱ]','ا',s); s=s.replace('ى','ي').replace('ی','ي').replace('ک','ك').replace('ة','ه')
    s=digits(s); s=re.sub(r'[^\u0621-\u064a]+',' ',s)
    s=re.sub(r'\bالسموات\b','السماوات',s)          # spelling only
    s=re.sub(r'\bيا (?=ذا\b)','يا ',s)
    return s.split()
NUM=r'(?:ثلاثا وثلاثين|اربعا وثلاثين|ثلاث|اربع|سبع|عشر|مائه|مئه|ثلاثا|سبعا|عشرا)'
WHEN=r'(?: (?:اذا|حين) (?:اصبح|امسي|يصبح|يمسي))?(?: في (?:اليوم|الصباح او المساء|الصباح والمساء)(?: او فيهما جميعا)?)?'
NOTE=re.compile(r'(?: |^)((?:'+NUM+r'(?: مرات| مره)?'+WHEN+r'(?: او مره واحده عند الكسل)?(?: بعد صلاه المغرب والصبح)?|(?:اذا|حين) اصبح|(?:اذا|حين) امسي|بعد السلام من صلاه الفجر|يفعل ذلك ثلاث مرات))$')
EVE=re.compile(r' (?:و?اذا امسي قال|وفي المساء(?: يقول)?) .*$')
def split_core(tokens):
    """-> (core words, count/time note at the end, evening note)"""
    s=' '.join(tokens); eve=''
    m=EVE.search(s)
    if m: eve=m.group(0).strip(); s=s[:m.start()]
    note=''
    m=NOTE.search(s)
    if m and m.start()>0: note=m.group(1); s=s[:m.start()].strip()
    if not note and eve:
        m=NOTE.search(eve)
        if m: note=m.group(1); eve=eve[:m.start()]
    return s,note,eve
VAL=[('ثلاثا وثلاثين',33),('اربعا وثلاثين',34),('ثلاث',3),('اربع',4),('سبع',7),('عشر',10),('ماىه',100),('مائه',100),('مئه',100)]
def count(n):
    for k,v in VAL:
        if n.startswith(k) or ' '+k in ' '+n: return v
# ---------- footnotes
def cut_notes(s,first=None):
    """body, {n:footnote text}; the footnotes stand after the body and begin with the body's own first mark"""
    d=digits(s); ms=list(MARK.finditer(d))
    if not ms: return s,{}
    n0=ms[0].group(1); second=[m for m in ms[1:] if m.group(1)==n0]
    if not second:
        return s,None                                  # marks but no footnotes in the row (book 819)
    st=second[-1]                                      # the last one: some translations give letters and meaning, each with the mark
    body=s[:st.start()]; rest=s[st.start():]; dr=digits(rest); r=list(MARK.finditer(dr)); notes={}
    seq=[]; want=[m.group(1) for m in MARK.finditer(digits(body))]
    for m in r:
        if len(seq)<len(want) and m.group(1)==want[len(seq)]: seq.append(m)
    for i,m in enumerate(seq): notes[m.group(1)]=rest[m.end():(seq[i+1].start() if i+1<len(seq) else len(rest))].strip()
    return body,notes
def drop_marks(s,known=()):
    for n in known:                                    # the same marks when the book prints them badly: (107), {107], ))107
        d=digits(s)
        for m in reversed(list(re.finditer(r'\s*[\[\](){}]\s*%s\s*[\[\](){}]|(?<=[)\].!"”])\s*%s\s*$'%(n,n),d))): s=s[:m.start()]+s[m.end():]
    d=digits(s); out=[];p=0
    for m in MARK.finditer(d):
        out.append(s[p:m.start()]); p=m.end()
        if out[-1][-1:] in '.۔।' and s[p:p+1]==out[-1][-1:]: p+=1      # "… . [15]." -> one full stop
    return re.sub(r'\s+',' ',''.join(out)+s[p:]).strip()
