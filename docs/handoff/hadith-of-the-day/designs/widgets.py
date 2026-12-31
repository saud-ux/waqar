import json
d={h['id']:h for h in json.load(open('/home/user/waqar/docs/handoff/hadith-of-the-day/candidates.json'))['hadeeths']}
def parts(i):
    t=d[i]['hadeeth']; a=t.index('«'); return t[:a].strip(), t[a:].rstrip(' .')
I,H=parts('4717'); I2,H2=parts('5797'); X=d['4717']['explanation'].strip(); AT=d['4717']['attribution']; A2=d['5797']['attribution']
star='<svg class="st {}" width=15 height=15 viewBox="0 0 30 30" fill=#FBF6EA stroke=#B5873F stroke-width=2><rect x=6 y=6 width=18 height=18 /><rect x=6 y=6 width=18 height=18 transform="rotate(45 15 15)"/><circle cx=15 cy=15 r=4 /></svg>'
def arch(w,h):
    m=w/2; s=w*.36 if w<200 else w*.42; t=9; k=46 if h<200 else 74
    p=lambda g:f'M{m-s+g} {h} V{t+k} C{m-s+g} {t+k*.45} {m-s*.45} {t+k*.5} {m} {t+g} C{m+s*.45} {t+k*.5} {m+s-g} {t+k*.45} {m+s-g} {t+k} V{h}'
    return f'<svg style="position:absolute;inset:0" width={w} height={h} fill=none stroke=#D9B56E><path d="{p(0)}" stroke-width=1.4 fill="#ffffff0d"/><path d="{p(5)}" stroke-width=.6 opacity=.7 /></svg>'
def deco(k,w,h):
    if k=='ivory': return '<i class=f1></i><i class=f2></i>'+''.join(star.format(c) for c in('tl','tr','bl','br'))
    if k=='arch': return arch(w,h)
    if k=='calm': return '<i class=rule></i>'
    return ''
def wid(k,size,long=False):
    w,h={'s':(158,158),'m':(338,158),'l':(338,354)}[size]
    i,t,a=(I2,H2,A2) if long else (I,H,AT)
    if size=='s' and long: mid='<p class=topic>الأخلاق الحميدة</p><p class=read>اقرأ</p>'
    else:
        mid=(f'<p class=n>{i}</p>' if size=='l' else '')+f'<p class=h>{t}</p>'+(f'<p class=x>{X}</p>' if size=='l' else '')
    return f'<div class="w {k} {size}" style="width:{w}px;height:{h}px">{deco(k,w,h)}<div class=in><p class=t>حديث اليوم</p><div class=mid><div class=fit>{mid}</div></div><p class=a>{a}</p></div></div>'
L=[('ivory','1','الإطار العاجي','مثل «آية اليوم»'),('photo','2','الصورة','مثل «اسم اليوم»'),('sky','3','سماء الوقت','تتغيّر مع كل صلاة'),('wall','4','ظل الجدار','صورة فاتحة هادئة'),('arch','5','المحراب','أخضر وخط ذهبي'),('calm','6','الهادئ','بلا إطار، والحديث أكبر')]
css='''@font-face{font-family:Ami;src:url(Amiri-Regular.ttf)}@font-face{font-family:Plex;src:url(IBMPlexSansArabic-Medium.ttf)}
*{margin:0;box-sizing:border-box}body{background:#8b9188;font-family:Plex;padding:22px 24px 26px;width:760px;color:#fff}.g{display:flex;gap:36px}.c{width:338px}
h2{font:500 21px Plex;text-align:center}h2+p{font-size:13px;text-align:center;opacity:.85;margin-bottom:12px}.r{display:flex;gap:22px;margin:18px 0}
.w{position:relative;border-radius:24px;overflow:hidden;box-shadow:0 5px 16px #0003}.in{position:absolute;inset:13px 15px;display:flex;flex-direction:column;text-align:center}
.mid{flex:1;min-height:0;display:flex;align-items:center;justify-content:center}.fit{width:100%;padding-top:6px;text-wrap:balance}.x{text-wrap:wrap}.t,.a{font-size:11.5px;line-height:1.5}.h{font:400 23px/1.72 Ami}.s .h{font-size:18px}.l .h{font-size:25px}.n{font:400 13.5px/1.7 Ami;opacity:.92}.x{font-size:12.5px;line-height:1.75;margin-top:9px;padding-top:9px;border-top:1px solid #8886}
.topic{font-size:17px}.read{font-size:12.5px;display:inline-block;margin-top:9px;padding:4px 20px;border-radius:15px;border:1px solid currentColor}
.ivory{background:#FBF6EA;color:#24503A}.ivory .in{inset:15px 24px}.ivory.s .in{inset:16px 18px}.ivory .t{align-self:center;color:#6b4a1c;background:#F3E8CF;border:1px solid #DCC9A0;border-radius:12px;padding:0 13px;font-size:11px}.ivory .a{color:#6b4a1c}
.f1,.f2{position:absolute;inset:7px;border:1.5px solid #DCC9A0;border-radius:17px}.f2{inset:11px;border-width:.8px;border-radius:14px}.st{position:absolute}.st.tl{top:6px;left:6px}.st.tr{top:6px;right:6px}.st.bl{bottom:6px;left:6px}.st.br{bottom:6px;right:6px}
.photo{background:linear-gradient(#0d121680,#0d1216a8),url(waqar_name_61.webp) center 44%/cover;color:#FFF9EC;text-shadow:0 1px 6px #000a}.photo .a,.sky .a,.arch .a{color:#EFD9A6}.photo .in,.sky .in,.calm .in{text-align:right}
.sky{background:linear-gradient(#26305a,#7b4f72 58%,#c9785a);color:#FFF9EC;text-shadow:0 1px 5px #0007}.sky .a{color:#FFE9BF}
.wall{background:linear-gradient(#fff6e659,#fff6e659),url(20-wall-shadow.jpg) 45% 30%/135%;color:#3a2914}.wall .a,.wall .t{color:#6b4319}
.arch{background:linear-gradient(#1f4a33,#12301f);color:#FFF9EC}.arch .t{color:#EFD9A6}.arch.m .in{inset:22px 44px 10px}.arch.s .in{inset:27px 30px 9px}.arch.l .in{inset:44px 42px 14px}.arch.s .t,.arch.s .a{font-size:10px}
.arch.s .topic{font-size:14.5px;line-height:1.4}.arch.s .read{margin-top:6px;padding:2px 16px;font-size:11.5px}
.calm{background:#F7F3EA;color:#1d3a2b}.calm .in{inset:13px 26px 13px 15px}.rule{position:absolute;right:13px;top:16px;bottom:16px;width:3px;border-radius:2px;background:#C9A25A}.calm .t{color:#8a6426}.calm .a{color:#6f6757}.calm .h{font-size:26px}.calm.s .h{font-size:20px}.calm.l .h{font-size:28px}'''
js='''document.fonts.ready.then(()=>{const r=[];document.querySelectorAll('.fit').forEach(f=>{const m=f.parentElement,h=f.querySelector('.h'),x=f.querySelector('.x');let s=h?parseFloat(getComputedStyle(h).fontSize):0;
const over=()=>f.scrollHeight>m.clientHeight;while(h&&over()&&s>12){s-=.5;h.style.fontSize=s+'px'}
r.push([f.closest('.w').className,s,over()])});document.title=JSON.stringify(r)})'''
for n in range(3):
    b=''.join(f'<div class=c><h2>{no}. {t}</h2><p>{s}</p>{wid(k,"m")}<div class=r>{wid(k,"s")}{wid(k,"s",True)}</div>{wid(k,"m",True)}<div style="height:18px"></div>{wid(k,"l")}</div>' for k,no,t,s in L[n*2:n*2+2])
    open(f'p{n+1}.html','w').write(f'<!DOCTYPE html><html dir=rtl lang=ar><meta charset=utf-8><style>{css}</style><body><div class=g>{b}</div><script>{js}</script>')
