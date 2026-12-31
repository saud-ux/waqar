import json,sqlite3,shutil
R='/home/user/waqar/progressive/phase-08/WaqarXcodeStarter/App/Resources/'
c=sqlite3.connect(f'file:{R}Quran/waqar_hafs.sqlite?mode=ro',uri=True)
V,SN=c.execute('select uthmani,sura_name_ar from verse where sura=3 and aya=139').fetchone()
nm=json.load(open(R+'Names/waqar_names.json')); nm=nm if isinstance(nm,list) else next(v for v in nm.values() if isinstance(v,list))
n=[x for x in nm if x['name']=='المتعالي'][0]; print(n['id'],V,SN)
shutil.copy(f"{R}Names/waqar_name_{n['id']:02}.webp",'name.webp')
h=[x for x in json.load(open('/home/user/waqar/docs/handoff/hadith-of-the-day/candidates.json'))['hadeeths'] if x['id']=='4717'][0]
t=h['hadeeth']; H=t[t.index('«'):].rstrip(' .'); AT=h['attribution']
ic={'مشاركة':'<path d="M8 1.5v8M5 4.2 8 1.4l3 2.8M4 7H2.8v7.5h10.4V7H12"/>','اقرأ الشرح':'<path d="M3 3h10M3 7h10M3 11h6"/>','اقرأ في المصحف':'<path d="M8 4C6 2.6 4 2.5 1.8 3v9.5C4 12 6 12.2 8 13.6c2-1.4 4-1.600 6.200-1.100V3C12 2.500 10 2.600 8 4zm0 0v9.500"/>'}
pill=lambda x:f'<span class=pill><svg width=12 height=12 viewBox="0 0 16 16" fill=none stroke=currentColor stroke-width=1.5 stroke-linecap=round stroke-linejoin=round>{ic[x]}</svg>{x}</span>'
star='<svg class="st {}" width=15 height=15 viewBox="0 0 30 30" stroke=#B5873F stroke-width=2><rect x=6 y=6 width=18 height=18 /><rect x=6 y=6 width=18 height=18 transform="rotate(45 15 15)"/><circle cx=15 cy=15 r=4 /></svg>'
FR='<i class=f1></i><i class=f2></i>'+''.join(star.format(x) for x in('tl','tr','bl','br'))
def arch(w,hh):
    m=w/2;s=w*.475;t=8;k=46
    p=lambda g:f'M{m-s+g} {hh} V{t+k} C{m-s+g} {t+k*.45} {m-s*.45} {t+k*.5} {m} {t+g} C{m+s*.45} {t+k*.5} {m+s-g} {t+k*.45} {m+s-g} {t+k} V{hh}'
    return f'<svg class=ar viewBox="0 0 {w} {hh}" preserveAspectRatio=none fill=none stroke=#D9B56E><path d="{p(0)}" stroke-width=1.3 fill="#ffffff0b"/><path d="{p(5)}" stroke-width=.6 opacity=.7 /></svg>'
T={'n':'اسم اليوم','h':'حديث اليوم','v':'آية اليوم'}
B={'n':'<p class=N>المتعالي</p>','h':f'<p class=H>{H}</p>','v':f'<p class=V>{V}</p>'}
F={'n':'','h':AT,'v':'سورة آل عمران • الآية 139'}
P={'h':['مشاركة','اقرأ الشرح'],'v':['مشاركة','اقرأ في المصحف']}
def deco(s,w,h): return FR if s=='gold' else arch(w,h) if s=='arch' else '<i class=o1></i><i class=o2></i>' if s in('color','orig') else ''
def home(s,k):
    ft='' if k=='n' else f'<div class=ft><span class=src>{F[k]}</span>{"".join(map(pill,P[k]))}</div>'
    return f'<div class="k {s} {k} home">{deco(s,346,{"n":126,"h":170,"v":170}[k])}<p class=t>{T[k]}</p><div class=b>{B[k]}</div>{ft}</div>'
def wid(s,k,z):
    w=346 if z=='m' else 163
    return f'<div class="k {s} {k} wd {z}" style="width:{w}px">{deco(s,w,163)}<p class=t>{T[k]}</p><div class=b>{B[k]}</div>'+(f'<p class=src>{F[k]}</p>' if F[k] else '')+'</div>'
L=[('orig','1','مثل صورتك','صورة للاسم، وصورة للحديث، والآية خضراء'),('pics','2','صور هادئة','الثلاثة كلها صور، بأوقات مختلفة من اليوم'),('color','3','ألوان وقار','كحلي وذهبي وأخضر، بلا صور'),('arch','4','المحراب','الثلاثة داخل محراب ذهبي'),('gold','5','الإطار العاجي','فاتح، بإطار ذهبي واحد للثلاثة')]
css='''@font-face{font-family:Ami;src:url(Amiri-Regular.ttf)}@font-face{font-family:Plex;src:url(IBMPlexSansArabic-Medium.ttf)}@font-face{font-family:Q;src:url(kfgqpc_hafs_v30.ttf)}@font-face{font-family:Ruq;src:url(ArefRuqaa-Bold.ttf)}
*{margin:0;box-sizing:border-box}body{background:#F3EEE6;font-family:Plex;width:780px;padding:24px 26px 30px;color:#1d3a2b}.g{display:flex;gap:36px}.col{width:346px;display:flex;flex-direction:column;gap:13px}
h1{font:500 25px Plex;text-align:center}h1+p{text-align:center;font-size:14px;color:#6f6757;margin-bottom:18px}h2{font:500 17px Plex}.r{display:flex;gap:20px}
.k{position:relative;border-radius:22px;overflow:hidden;padding:14px 17px;color:#FFF9EC;display:flex;flex-direction:column;box-shadow:0 5px 14px #3b2f1c26}.k>*{position:relative}.k>i,.k>svg{position:absolute}
.t{font-size:12px;line-height:1.4;opacity:.92}.b{flex:1;min-height:0;display:flex;align-items:center;justify-content:center;text-align:center}.b p{width:100%;text-wrap:balance}
.home.n{height:126px}.home.h,.home.v{height:172px}.wd{height:163px}
.N{font:700 76px/1.12 Ruq}.H{font:400 23px/1.7 Ami}.V{font:400 22px/1.85 Q}.wd.n .N{font-size:84px}.wd.n.s .N{font-size:50px}.s .N{font-size:40px}.s .H{font-size:17.5px}.s .V{font-size:17px;line-height:1.75}.s .src,.s .t{font-size:11px}
.ft{display:flex;align-items:center;gap:7px}.src{font-size:11.500px;line-height:1.4;color:#EFD9A6}.ft .src{flex:1;white-space:nowrap}.pill{display:flex;align-items:center;gap:5px;font-size:11px;padding:6px 11px;border-radius:16px;background:#ffffff21;border:1px solid #ffffff4d;white-space:nowrap}
.orig,.pics{text-shadow:0 1px 6px #0009}.orig.n,.pics.n{background:linear-gradient(#0d121659,#0d12168c),url(name.webp) center 45%/cover}.orig.h{background:linear-gradient(#0d121666,#0d121680),url(18-dunes-stars.jpg) center 78%/cover}
.orig.v,.color.v{background:linear-gradient(#2A5B3C,#17402A);text-shadow:none}.pics.h{background:linear-gradient(#0d121680,#0d121699),url(waqar_name_17.webp) center 45%/cover}.pics.v{background:linear-gradient(#0d121699,#0d121699),url(waqar_name_13.webp) center 38%/cover}
.o1,.o2{border-radius:50%;background:#ffffff0f}.o1{width:190px;height:190px;left:-60px;bottom:-110px}.o2{width:120px;height:120px;right:-34px;top:-58px}.orig.n i,.orig.h i{display:none}
.color.n{background:linear-gradient(#27405c,#16283d)}.color.h{background:linear-gradient(#a97a2f,#7d5519)}.color.h .src{color:#FFF1CF}
.arch{background:linear-gradient(#1f4a33,#12301f)}.arch.n{background:linear-gradient(#1e3850,#102233)}.arch.h{background:linear-gradient(#573f22,#35240f)}.ar{inset:0;width:100%;height:100%}.arch .t{text-align:center;color:#EFD9A6;margin-top:13px}.arch{padding:12px 32px}.arch.s{padding:12px 22px}.arch.home.n{height:140px}.arch.home.h,.arch.home.v{height:192px}.arch .H{font-size:21px}.arch .V{font-size:20px}.arch.s .H{font-size:15.500px}.arch.s .V{font-size:15px}.arch .pill{padding:6px 8px;gap:4px;font-size:10.500px}.arch .src{font-size:10.500px}.arch.wd .src{text-align:center}
.gold{background:#FBF6EA;color:#24503A;padding:17px 24px}.gold .t{align-self:center;color:#6b4a1c;background:#F3E8CF;border:1px solid #DCC9A0;border-radius:12px;padding:0 13px;font-size:11px;opacity:1}.gold .src{color:#6b4a1c}.gold.wd .src{text-align:center}.gold .pill{background:#24503a0d;border-color:#24503a40}.gold.home.n{height:138px}.gold.home.h,.gold.home.v{height:184px}.gold.s{padding:16px 18px}.gold.s .H{font-size:16.500px}
.arch.home .ft{margin:0 -5px}.gold.home .ft{margin:0 -6px}
.f1,.f2{inset:7px;border:1.5px solid #DCC9A0;border-radius:15px}.f2{inset:11px;border-width:.8px;border-radius:12px}.st{fill:#FBF6EA}.tl{top:6px;left:6px}.tr{top:6px;right:6px}.bl{bottom:6px;left:6px}.br{bottom:6px;right:6px}'''
js='''document.fonts.ready.then(()=>{const r=[];document.querySelectorAll('.b').forEach(b=>{const p=b.firstChild;let s=parseFloat(getComputedStyle(p).fontSize),o=()=>p.offsetHeight>b.clientHeight||p.scrollWidth>p.clientWidth+1;while(o()&&s>13){s-=.5;p.style.fontSize=s+'px'}r.push(b.parentElement.className+' '+s+(o()?' OVER':''))});document.querySelectorAll('.ft').forEach(f=>{if(f.scrollWidth>f.clientWidth+1)r.push('FT '+f.parentElement.className)});document.title=r.join('; ')})'''
for s,no,t,d in L:
    open(f't{no}.html','w').write(f'<!DOCTYPE html><html dir=rtl lang=ar><meta charset=utf-8><style>{css}</style><body><h1>{no}. {t}</h1><p>{d}</p><div class=g><div class=col><h2>في الرئيسية: زاد اليوم</h2>{home(s,"n")}{home(s,"h")}{home(s,"v")}</div><div class=col><h2>الويدجت</h2>{wid(s,"n","m")}{wid(s,"h","m")}{wid(s,"v","m")}</div></div><h2 style="margin:20px 0 12px">الويدجت الصغير</h2><div class=r style="gap:32px;justify-content:center">{wid(s,"n","s")}{wid(s,"h","s")}{wid(s,"v","s")}</div><script>{js}</script>')
