#!/usr/bin/env python3
"""Writes the web page of every dhikr link (D230): site/d/<ID>.html for waqarapp.com/d/<ID>.

    python3 build_dhikr_pages.py

Someone without WAQAR (or with an older one) who taps a shared dhikr's link lands here: design 57
version 1 «أوضح». The whole page is the counter, the dhikr in its middle, the number rolls under it,
a ripple grows from the finger, a bar fills on top, and a download card at the bottom glows once when
the count is done. No Apple Smart App Banner (owner). The App Store button only; Android has no
Google Play page yet, so Android phones get a plain line instead of a button.

The words come from dhikr_texts.json, which the app's own code writes (android core test
DhikrWebTextsTest), so the page says exactly what the app's adhkar page says. Verses are shown in the
KFGQPC mushaf font, unmodified, and only pages with verses load it.

Each page is one small file: its words, style and script are inside it, so it opens fast on a phone;
the two Plex faces (a subset of the OFL font) are cached once for every page.
"""
import html, json, os

HERE = os.path.dirname(os.path.abspath(__file__))
SITE = os.path.join(HERE, 'site')
APP_STORE = 'https://apps.apple.com/app/id6827076271'

ICONS = {
    'morning': '<circle cx="12" cy="12" r="4" fill="currentColor"/><path d="M12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6 7 7M17 17l1.4 1.4M18.4 5.6 17 7M7 17l-1.4 1.4"/>',
    'evening': '<path d="M19.5 14.5A8 8 0 0 1 9.5 4.5a8 8 0 1 0 10 10z" fill="currentColor"/>',
    'sleepAndWaking': '<path d="M19.5 14.5A8 8 0 0 1 9.5 4.5a8 8 0 1 0 10 10z" fill="currentColor"/>',
}
STAR = '<path d="M12 3.5l2.5 5.6 6 .6-4.5 4 1.3 6-5.3-3.1-5.3 3.1 1.3-6-4.5-4 6-.6z" fill="currentColor"/>'


def times(n):
    return 'مرة واحدة' if n == 1 else 'مرتين' if n == 2 else f'{n} مرات' if n <= 10 else f'{n} مرة'


PAGE = '''<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<title>{title} · وقار</title>
<meta name="description" content="{desc}">
<meta name="theme-color" content="#F5F0E8" media="(prefers-color-scheme: light)">
<meta name="theme-color" content="#121110" media="(prefers-color-scheme: dark)">
<meta property="og:type" content="website">
<meta property="og:site_name" content="وقار">
<meta property="og:title" content="{title}">
<meta property="og:description" content="{desc}">
<meta property="og:url" content="https://waqarapp.com/d/{id}">
<meta property="og:image" content="https://waqarapp.com/og.png">
<link rel="canonical" href="https://waqarapp.com/d/{id}">
<link rel="icon" href="/favicon-32.png" sizes="32x32">
<link rel="apple-touch-icon" href="/apple-touch-icon.png">
<link rel="preload" href="/d/fonts/plex-400.woff" as="font" type="font/woff" crossorigin>
<link rel="preload" href="/d/fonts/plex-700.woff" as="font" type="font/woff" crossorigin>
<style>
@font-face{{font-family:Plex;font-weight:400;font-display:swap;src:url(/d/fonts/plex-400.woff) format("woff")}}
@font-face{{font-family:Plex;font-weight:700;font-display:swap;src:url(/d/fonts/plex-700.woff) format("woff")}}
@font-face{{font-family:Mushaf;font-display:swap;src:url(/d/fonts/kfgqpc_hafs_v30.ttf) format("truetype")}}
:root{{--page:#F5F0E8;--card:#FFFAF3;--ink:#25372B;--muted:#6B6459;--acc:#254D32;--gold:#B5873F;--zone:rgba(255,250,243,.55);--track:#E4DBCB;--done:#E3ECDD;--onacc:#FFFAF3;--e:cubic-bezier(.22,.8,.25,1);color-scheme:light dark}}
@media(prefers-color-scheme:dark){{:root{{--page:#121110;--card:#1C1A17;--ink:#EEE8DF;--muted:#ABA294;--acc:#D9B56E;--zone:rgba(255,255,255,.03);--track:#2B2722;--done:#2A2418;--onacc:#1A1407}}.sun{{background:linear-gradient(135deg,#3A3226,#24211D)!important;color:#D9B56E!important}}}}
*,*::before,*::after{{box-sizing:border-box}}*{{-webkit-tap-highlight-color:transparent}}
html,body{{margin:0;height:100%;background:var(--page)}}
body{{color:var(--ink);font:15px/1.6 Plex,system-ui,sans-serif;display:flex;flex-direction:column;min-height:100dvh;user-select:none;-webkit-user-select:none;-webkit-text-size-adjust:100%}}
button{{font:inherit;color:inherit;border:0;background:none;padding:0;cursor:pointer;touch-action:manipulation}}button:focus-visible,a:focus-visible{{outline:2.5px solid var(--gold);outline-offset:2px}}
svg,img{{display:block;flex:none}}p{{margin:0}}
.pg{{flex:1;min-height:0;width:100%;max-width:520px;margin:0 auto;display:flex;flex-direction:column;align-items:center;padding:calc(14px + env(safe-area-inset-top)) 18px calc(22px + env(safe-area-inset-bottom))}}
.sec{{display:flex;align-items:center;gap:8px;font-weight:700;font-size:14.5px;margin:0}}.sun{{width:27px;height:27px;border-radius:9px;background:linear-gradient(135deg,#E9C25E,#C6952B);color:#fff;display:grid;place-items:center}}
.bar{{width:100%;height:8px;border-radius:9px;background:var(--track);overflow:hidden;margin-top:12px;flex:none}}.bar i{{display:block;height:100%;width:0;background:var(--acc);border-radius:9px;transition:width .3s var(--e)}}
.big{{position:relative;flex:1;min-height:340px;width:100%;display:flex;flex-direction:column;align-items:center;justify-content:center;border-radius:32px;overflow:hidden;transition:background .5s;margin:12px 0 14px;background:var(--zone);padding:18px 0}}
.dh{{position:relative;text-align:center;text-wrap:balance;font-size:27px;line-height:1.9;padding:0 22px;margin:0 0 10px;font-weight:400}}.dh.l{{font-size:20px}}.dh.xl{{font-size:17px;line-height:1.85}}.dh span{{display:block}}.dh .q{{font-family:Mushaf,Plex,serif;font-size:1.18em;line-height:2.05}}
.num{{position:relative;height:92px;width:100%;overflow:hidden;flex:none}}.num b{{position:absolute;inset:0;display:grid;place-items:center;font-size:78px;line-height:1;font-weight:700;letter-spacing:-2px}}
.big small{{position:relative;font-size:15px;color:var(--muted);font-weight:700;margin-top:4px;min-height:26px}}
.rp{{position:absolute;width:40px;height:40px;margin:-20px 0 0 -20px;border-radius:50%;background:var(--acc);opacity:.18;pointer-events:none;animation:rp .6s ease-out forwards}}@keyframes rp{{to{{transform:scale(9);opacity:0}}}}
.big.done{{background:var(--done)}}.big.done .num b{{color:var(--acc)}}
.dl{{width:100%;display:flex;align-items:center;gap:12px;background:var(--card);color:var(--ink);border-radius:24px;padding:12px;box-shadow:0 8px 24px rgba(50,38,15,.16);flex:none;text-decoration:none}}.dl>div{{flex:1;text-align:right}}.dl b{{display:block;font-size:15.5px;line-height:1.4}}.dl small{{font-size:13px;color:var(--muted);line-height:1.4;display:block}}
.dl .get{{height:46px;padding:0 20px;border-radius:99px;background:var(--acc);color:var(--onacc);font-weight:700;display:grid;place-items:center;flex:none}}.lg{{width:46px;height:46px;border-radius:12px;flex:none}}
.dl.go{{animation:go 1.4s ease-in-out 2}}@keyframes go{{50%{{transform:scale(1.035);box-shadow:0 0 0 3px var(--acc),0 8px 24px rgba(50,38,15,.16)}}}}
.sr{{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)}}
@media(prefers-reduced-motion:reduce){{*{{transition-duration:.01ms!important;animation-duration:.01ms!important}}}}
</style>
</head>
<body>
<main class="pg">
<p class="sec"><span class="sun">{icon}</span>{section}</p>
<div class="bar" aria-hidden="true"><i id="br"></i></div>
<button class="big" id="big" aria-label="عدّ: {title_attr}" aria-describedby="bs">
<span class="dh {size}" id="dh">{words}</span>
<span class="num" id="num" aria-hidden="true"><b>0</b></span>
<small id="bs" aria-live="polite">اضغط في أي مكان وعدّ</small>
</button>
<a class="dl" id="dl" href="{store}" rel="noopener"><img class="lg" src="/apple-touch-icon.png" alt="" width="46" height="46"><div><b>كمّل أذكارك في وقار</b><small id="dls">الأذكار والصلاة والقرآن</small></div><span class="get" id="get">حمّله</span></a>
</main>
<script>
(()=>{{const N={count},$=s=>document.getElementById(s),big=$('big'),box=$('num'),dl=$('dl'),reduce=matchMedia('(prefers-reduced-motion:reduce)').matches;
const OK='<svg viewBox="0 0 24 24" width="74" height="74" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M6 12.5l4 4L18 8"/></svg>';
let n=0;
// Android has no Google Play page yet: a plain line, no button.
if(/Android/i.test(navigator.userAgent)){{$('get').remove();$('dls').textContent='على App Store، وقريبًا على أندرويد';dl.removeAttribute('href');dl.setAttribute('role','note')}}
function roll(v){{const old=box.lastElementChild,nw=document.createElement('b');nw.innerHTML=v;box.append(nw);
 if(reduce||!old||!nw.animate){{[...box.children].forEach(x=>x!==nw&&x.remove());return}}
 [...box.children].slice(0,-2).forEach(x=>x.remove());old.animate([{{transform:'none',opacity:1}},{{transform:'translateY(-70%)',opacity:0}}],{{duration:260,easing:'ease-in',fill:'forwards'}});setTimeout(()=>old.remove(),270);
 nw.animate([{{transform:'translateY(70%)',opacity:0}},{{transform:'none',opacity:1}}],{{duration:300,easing:'cubic-bezier(.2,.9,.3,1.2)'}})}}
big.addEventListener('click',e=>{{if(n>=N)return;n++;navigator.vibrate&&navigator.vibrate(8);
 const r=big.getBoundingClientRect();if(e.clientX||e.clientY){{const p=document.createElement('i');p.className='rp';p.style.left=(e.clientX-r.left)+'px';p.style.top=(e.clientY-r.top)+'px';big.append(p);setTimeout(()=>p.remove(),650)}}
 const done=n>=N;roll(done?OK:n);$('br').style.width=n/N*100+'%';$('bs').textContent=done?'تقبّل الله منك':'من '+N;big.classList.toggle('done',done);
 if(done){{dl.classList.remove('go');void dl.offsetWidth;dl.classList.add('go')}}}});
}})();
</script>
</body>
</html>
'''


def page(d):
    words = ''.join(f'<span class="q">{html.escape(p["t"])}</span>' if p.get('q') else f'<span>{html.escape(p["t"])}</span>' for p in d['words'])
    length = sum(len(p['t']) for p in d['words'])
    size = 'xl' if length > 260 else 'l' if length > 80 else ''
    plain = ' '.join(p['t'] for p in d['words'])
    desc = f'{times(d["count"])} · {d["section"]} — افتحه وعدّه في وقار'
    out = PAGE.format(
        id=d['id'], title=html.escape(d['title']), title_attr=html.escape(d['title'], quote=True), desc=html.escape(desc, quote=True),
        section=html.escape(d['section']), icon=f'<svg viewBox="0 0 24 24" width="17" height="17" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">{ICONS.get(d["sectionId"], STAR)}</svg>',
        size=size, words=words, count=d['count'], store=APP_STORE,
    )
    # Pages without verses never ask for the mushaf font.
    if not any(p.get('q') for p in d['words']):
        out = out.replace('@font-face{font-family:Mushaf;font-display:swap;src:url(/d/fonts/kfgqpc_hafs_v30.ttf) format("truetype")}\n', '')
    assert plain and '{' not in words
    return out


def main():
    texts = json.load(open(os.path.join(HERE, 'dhikr_texts.json'), encoding='utf-8'))
    folder = os.path.join(SITE, 'd')
    os.makedirs(folder, exist_ok=True)
    known = set()
    for d in texts:
        known.add(d['id'] + '.html')
        with open(os.path.join(folder, d['id'] + '.html'), 'w', encoding='utf-8', newline='\n') as f:
            f.write(page(d))
    # A dhikr the app no longer has loses its page.
    for name in os.listdir(folder):
        if name.endswith('.html') and name not in known:
            os.remove(os.path.join(folder, name))
    print(len(texts), 'pages in', folder)


if __name__ == '__main__':
    main()
