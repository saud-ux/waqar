import json,re
S='/tmp/claude-0/s/199797892659/scratchpad/'
q=json.load(open(S+'tajdata/qpc-hafs-tajweed.json'))
AR=lambda n:str(n).translate(str.maketrans('0123456789','٠١٢٣٤٥٦٧٨٩'))
M={'madda_necessary':('L','مد لازم'),'madda_obligatory_mottasel':('W','مد ٤ أو ٥ حركات'),'madda_obligatory_monfasel':('W','مد ٤ أو ٥ حركات'),
'madda_permissible':('J','مد عارض للسكون'),'ghunnah':('n','غنّة'),'ikhafa':('k','إخفاء'),'idgham_ghunnah':('d','إدغام بغنّة'),'iqlab':('b','إقلاب'),
'ikhafa_shafawi':('m','إخفاء شفوي'),'qalaqah':('q','قلقلة'),'idgham_wo_ghunnah':('x','إدغام بلا غنّة'),'ham_wasl':('g','لا يُنطق'),
'laam_shamsiyah':('g','لا يُنطق'),'slnt':('g','لا يُنطق'),'idgham_mutajanisayn':('g','لا يُنطق'),'idgham_mutaqaribayn':('g','لا يُنطق'),'idgham_shafawi':('S','إدغام شفوي')}
def word(t):
    def rep(m):
        c=m[1]
        if c=='madda_normal': return m[2]
        code,title=M[c];return f'<span class="r r{code}" title="{title}">{m[2]}</span>'
    return re.sub(r"<rule class=['\"]?([a-z_]+)['\"]?>([^<]*)</rule>",rep,t)
def section(sid,name,num,s,a0,a1):
    out=[]
    for a in range(a0,a1+1):
        ws=[];i=1
        while f'{s}:{a}:{i}' in q:
            t=q[f'{s}:{a}:{i}']['text']
            if re.fullmatch(r'[٠-٩]+',t): ws.append(f'<span class="end">۝{t}</span>')
            else: ws.append(f'<span class="w" data-k="{s}:{a}" data-i="{i}">{word(t)}</span>')
            i+=1
        out.append(f'<span class="aya" id="a{s}-{a}">'+' '.join(ws)+'</span>')
    return out, f'<section id="{sid}"><h2>{{SVG}}سورة {name} <small>{AR(num)} (الآيات {AR(a0)}–{AR(a1)})</small></h2><div class="q">'+' '.join(out)+'</div></section>'
p=S+'tajold/index.html';h=open(p,encoding='utf-8').read()
svg=re.search(r'<section id="s13"><h2>(<svg.*?</svg>)',h)[1]
NEW=[('s14','مَرۡيَمَ',19,19,1,11,'مريم ١–١١'),('s15','التَّوۡبَةِ',9,9,1,5,'التوبة ١–٥'),('s16','المُؤۡمِنُونَ',23,23,93,100,'المؤمنون ٩٣–١٠٠'),('s17','المُرۡسَلَاتِ',77,77,16,28,'المرسلات ١٦–٢٨')]
html='';nav=''
for sid,name,num,s,a0,a1,lab in NEW:
    _,sec=section(sid,name,num,s,a0,a1);html+=sec.replace('{SVG}',svg);nav+=f'<a href="#{sid}">{lab}</a>'
i=h.index('</section>',h.index('<section id="s13"'))+10
h=h[:i]+html+h[i:]
h=h.replace('<a href="#s13">الناس</a></nav>','<a href="#s13">الناس</a>'+nav+'</nav>',1)
assert nav in h
h=h.replace('<b>١٤</b> سورة ومقطع للمراجعة','<b>١٨</b> سورة ومقطع للمراجعة',1)
assert '<b>١٨</b>' in h
open(p,'w',encoding='utf-8').write(h);print('ok')
