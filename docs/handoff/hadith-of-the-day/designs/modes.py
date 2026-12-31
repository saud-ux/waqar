exec(open('trio.py').read().split("for s,no,t,d in L:")[0])
css=css.replace('width:780px;padding:24px 26px 30px','width:1180px;padding:26px 22px 30px;background:#8b9188').replace('.g{display:flex;gap:36px}','.g{display:flex;gap:22px}')
css+='''
h1,h1+p{color:#fff}h3{font:500 19px Plex;text-align:center;color:#fff;margin-bottom:10px}
.ph{width:364px;border-radius:34px;padding:20px 12px 18px;display:flex;flex-direction:column;gap:12px;background:var(--p);color:var(--i)}.ph h2{font-size:17.5px;margin:2px 6px -2px}
.ph .home{width:340px!important}.ph .n .N{position:relative;top:-6px}.ph .pill{padding:6px 9px}
.two{display:flex;gap:12px}.two div{flex:1;background:var(--c);border-radius:20px;padding:15px 12px;display:flex;gap:9px;align-items:center;font-size:13.500px;box-shadow:0 4px 12px #3b2f1c14}.two small{display:block;font-size:11px;color:var(--m)}
.sun{width:36px;height:36px;border-radius:12px;background:linear-gradient(#d0a04a,#a5752a);display:grid;place-items:center}.ring{width:38px;height:38px;border-radius:50%;border:5px solid var(--r);display:grid;place-items:center;font-size:9px}
.L{--p:#F5F0E8;--c:#FFFAF3;--i:#25372B;--m:#766E63;--r:#e4dccb}.D{--p:#121110;--c:#1C1A17;--i:#F2EBDF;--m:#C2B8A8;--r:#2B2722}.O{--p:#1C2620;--c:#252F28;--i:#F1EBDD;--m:#C5C0AE;--r:#2E382F}
.D .home,.O .home{text-shadow:0 1px 6px #0009}
.L .home{color:#1f3527}.L .home .t{opacity:1}.L .home .src{color:#6b4319}.L .home .pill{background:#fffaf0a6;border-color:#25372b40}.L .home .N{color:#214a31}'''
VL={'L':'#fff8ea','D':'#0d1014','O':'#18221c'}
def ph(m,name,bg,tail):
    x=''
    for k in'nhv':
        b=bg[k]
        if not b.startswith('linear'):
            f,pos,a1,a2=b.split('|'); b=f'linear-gradient({VL[m]}{a1},{VL[m]}{a2}),url({f}) {pos if "/" in pos else pos+"/cover"}'
        x+=home('z',k).replace('style="','',1).replace('<div class="k z',f'<div style="background:{b}" class="k z',1)
    return f'<div><h3>{name}</h3><div class="ph {m}"><h2>يومك</h2><div class=two><div><span class=sun><svg width=20 height=20 viewBox="0 0 20 20" stroke=#fff stroke-width=1.700 stroke-linecap=round fill=#fff><circle cx=10 cy=10 r=3.200 /><path d="M10 2v2M10 16v2M2 10h2M16 10h2M4.300 4.300l1.400 1.400M14.300 14.300l1.400 1.400M4.300 15.700l1.400-1.400M14.300 5.700l1.400-1.400"/></svg></span><p>أذكار الصباح<small>0 من 25</small></p></div><div><span class=ring>0%</span><p>الختمة<small>0 من 604</small></p></div></div><h2>زاد اليوم</h2>{x}</div></div>'
A={'L':{'n':'waqar_name_06.webp|center 48%|4d|73','h':'20-wall-shadow.jpg|center 27%|66|66','v':'waqar_name_48.webp|center 40%|80|99'},
'D':{'n':'name.webp|center 45%|66|8c','h':'18-dunes-stars.jpg|center 78%|59|80','v':'19-mountains-stars.jpg|center 88%|59|80'},
'O':{'n':'waqar_name_37.webp|center 45%|66|99','h':'waqar_name_87.webp|center 58%|73|99','v':'waqar_name_23.webp|center 55%|99|b3'}}
B2={m:dict(A[m]) for m in A}
B2['L']['v']='linear-gradient(#e4ead8,#cfdabf)';B2['D']['v']='linear-gradient(#2B5A3C,#183F29)';B2['O']['v']='linear-gradient(#59633c,#3a4328)'
for i,(t,d,S) in enumerate([('أ. الثلاثة صور','الاسم والحديث والآية، كلها صور تتبع الوضع',A),('ب. الآية بلون','صورة للاسم وصورة للحديث، والآية بلون سادة يتبع الوضع',B2)],1):
    b=ph('L','فاتح',S['L'],'')+ph('D','داكن',S['D'],'')+ph('O','زيتوني',S['O'],'')
    open(f't{i}.html','w').write(f'<!DOCTYPE html><html dir=rtl lang=ar><meta charset=utf-8><style>{css}</style><body><h1>{t}</h1><p>{d}</p><div class=g>{b}</div><script>{js}</script>')
