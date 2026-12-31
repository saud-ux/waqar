import sys,re,json,html
sys.path.insert(0,'/tmp/claude-0/s/090231742991/scratchpad/enc16/names')
from fetch import *
S=['1549','1552','1565','1578','1616','1630','1634']
tx=lambda t: ' '.join(html.unescape(re.sub('<[^>]+>','',t)).split())
L='as bn fa pt te th tr'.split()
many([f'https://islamenc.com/{l}/enc/104/card/{c}' for l in L for c in S])
A='am as bn bs fa gu ha ka kmr ku lt mg mk mos my ne prs ps pt ro si sq sw te th tr vi wo'.split()
for c in S:
    print('==',c)
    for l in A:
        p=path(f'https://islamenc.com/{l}/enc/104/card/{c}')
        if not os.path.exists(p): print(l,'NONE'); continue
        t=open(p,encoding='utf-8').read(); b=re.search(r'<div class="pc-box"[^>]*>(.*?)</div>',t,re.S)
        print(l,'|',tx(re.search(r'<h1[^>]*>(.*?)</h1>',t,re.S)[1]),'|',tx(b[1])[:110] if b else 'NOBODY')
s=lambda x: re.sub('[\u064b-\u0652\u0640\u0670]','',x)
H=json.load(open(HERE+'/work/hadiths.json'))
for i,h in H.items():
    x=s(h['hadeeth'])
    for w in('مرضاة للرب','فيه الرب','أقرب ما يكون الرب','الله هو الحكم'):
        if w in x: print('HE',w,i,len(x),x[:300],h['grade'],h['attribution'])
