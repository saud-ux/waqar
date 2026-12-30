src=open('trio.py').read().split("for s,no,t,d in L:")[0]
exec(src)
css=css.replace('width:780px;padding:24px 26px 30px','width:850px;padding:24px 20px 28px;background:#8b9188').replace('.g{display:flex;gap:36px}','.g{display:flex;gap:24px;align-items:flex-start}')
css+='''
h1,h1+p{color:#fff}.ph{width:393px;background:#F4EFE9;border-radius:34px;overflow:hidden;padding-bottom:4px}.ph img{width:393px;display:block}.zad{padding:0 12px;display:flex;flex-direction:column;gap:12px}.zad h2{text-align:right;font-size:17.5px;margin:4px 6px -2px}
.zad .home{width:369px!important}
.lite{background:#FFF9F2;color:#1d3a2b;border-radius:22px}.lite .src{color:#8a6426}.lite .pill{background:#24503a0f;border-color:#24503a33}.lite .t{font-size:13px;color:#1d3a2b;opacity:1}
.hd{display:flex;align-items:center;gap:9px}.ti{width:30px;height:30px;border-radius:10px;display:grid;place-items:center;color:#fff}.lite.n .N{color:#24503A}
.one{border-radius:24px;overflow:hidden;box-shadow:0 5px 14px #3b2f1c26;background:linear-gradient(#1f3f4d,#1f4a33 45%,#143321);color:#FFF9EC}.one .home{box-shadow:none;border-radius:0;background:none;width:auto!important}.one .home+.home{border-top:1px solid #D9B56E59}
.car{display:flex;gap:10px;margin:0 -12px;padding:0 12px;overflow:hidden}.car .home{flex:none;width:318px!important;height:250px!important}.car .H{font-size:25px}.car .V{font-size:24px}.car .n .N{font-size:84px}.car .pill{padding:6px 9px;font-size:10.500px}.car .src{font-size:10.500px}
.car .pill svg{display:none}
.zad>.home.n .N,.one .home.n .N{position:relative;top:-7px}
.dots{display:flex;gap:6px;justify-content:center;margin:2px 0 6px}.dots i{width:7px;height:7px;border-radius:4px;background:#24503a40}.dots i:first-child{width:20px;background:#24503A}'''
G={'n':('#27405c','<path d="M8 1.500l1.900 4.200 4.600.5-3.400 3.100.9 4.500L8 11.500l-4 2.300.9-4.500L1.500 6.200l4.600-.5z"/>'),'h':('#b98533','<path d="M2 3h12v8H7l-3 3v-3H2z"/>'),'v':('#24603f',ic['اقرأ في المصحف'])}
def lite(k):
    x=home('lite',k); c,p=G[k]
    return x.replace(f'<p class=t>{T[k]}</p>',f'<div class=hd><span class=ti style="background:{c}"><svg width=16 height=16 viewBox="0 0 16 16" fill=none stroke=currentColor stroke-width=1.4 stroke-linejoin=round>{p}</svg></span><p class=t>{T[k]}</p></div>')
al=lambda f:''.join(map(f,'nhv'))
O=[('1','مثل صورتك','السحاب للاسم، والكثبان للحديث، والآية خضراء',al(lambda k:home('orig',k))),
('2','صور هادئة','الثلاثة كلها صور',al(lambda k:home('pics',k))),
('3','ألوان وقار','كحلي وذهبي وأخضر، مثل المربعات في الأعلى',al(lambda k:home('color',k))),
('4','بطاقات فاتحة','مثل بقية بطاقات «يومك»',al(lite)),
('5','بطاقة واحدة','الثلاثة في بطاقة واحدة، بينها خط ذهبي','<div class=one>'+al(lambda k:home('plain',k))+'</div>'),
('6','تقليب بالسحب','بطاقة كبيرة، وتسحب لترى التالية؛ الصفحة أقصر','<div class=car>'+al(lambda k:home('orig',k))+'</div><div class=dots><i></i><i></i><i></i></div>')]
for i in range(3):
    b=''.join(f'<div><h1>{n}. {t}</h1><p>{d}</p><div class=ph><img src=ctx.png><div class=zad><h2>زاد اليوم</h2>{x}</div><img src=bar.png style="margin-top:8px"></div></div>' for n,t,d,x in O[i*2:i*2+2])
    open(f't{i+1}.html','w').write(f'<!DOCTYPE html><html dir=rtl lang=ar><meta charset=utf-8><style>{css}</style><body><div class=g>{b}</div><script>{js}</script>')
