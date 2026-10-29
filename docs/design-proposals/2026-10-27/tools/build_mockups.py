"""WAQAR design-improvement mockups (proposals only). Writes HTML boards and renders PNGs with headless Chrome.

Before = real simulator screenshots (Phase 05 CI). After = proposals in the approved palette with ILLUSTRATIVE data.
Quran text comes from the bundled database, never typed by hand.
"""
import base64
import sqlite3
import subprocess
import sys
from pathlib import Path

REPO = Path(sys.argv[1])
OUT = Path(sys.argv[2])
OUT.mkdir(parents=True, exist_ok=True)
sys.path.insert(0, str(REPO / "docs/app-store/privacy/tools"))
import build_privacy_page as theme  # noqa: E402  (skyline + approved icon)

APP = REPO / "progressive/phase-08/WaqarXcodeStarter/App"
SHOTS = REPO / "docs/phases/phase-05-screenshots"
CHROME = r"C:/Program Files/Google/Chrome/Application/chrome.exe"


def b64(path: Path, mime: str) -> str:
    return f"data:{mime};base64," + base64.b64encode(path.read_bytes()).decode()


FONT = b64(APP / "Resources/Quran/kfgqpc_hafs_v30.ttf", "font/ttf")
db = sqlite3.connect(f"file:{APP / 'Resources/Quran/waqar_hafs.sqlite'}?mode=ro", uri=True)
VERSES = [r[0] for r in db.execute("select uthmani from verse where page=2 order by sura, aya")]
SURA = db.execute("select sura_name_ar from verse where sura=2 limit 1").fetchone()[0]


def display(text: str) -> str:  # same joiner the app inserts before the end-of-ayah mark
    return text.replace(" \u06DD", " \u2060\u06DD")


def arabic(n) -> str:
    return "".join("٠١٢٣٤٥٦٧٨٩"[int(c)] if c.isdigit() else c for c in str(n))


ICON = {
    "house": '<path d="M3 11 12 3l9 8v10h-6v-6H9v6H3z"/>',
    "book": '<path d="M4 4h7a2 2 0 0 1 2 2v14a2 2 0 0 0-2-2H4zM20 4h-5a2 2 0 0 0-2 2v14a2 2 0 0 1 2-2h5z"/>',
    "hands": '<path d="M8 21c-3-2-4-5-3-8l2-6 2 1-1 5 3-6 2 1-2 6 4-5 2 1-4 7c-1 3-2 4-5 4z"/>',
    "moon": '<path d="M15 3a9 9 0 1 0 6 13A7 7 0 0 1 15 3z"/>',
    "grid": '<path d="M3 3h8v8H3zM13 3h8v8h-8zM3 13h8v8H3zM13 13h8v8h-8z"/>',
    "bell": '<path d="M12 22a2.5 2.5 0 0 0 2.5-2.5h-5A2.5 2.5 0 0 0 12 22zM19 17H5l2-3V10a5 5 0 0 1 10 0v4z"/>',
    "pin": '<path d="M12 2a7 7 0 0 0-7 7c0 5 7 13 7 13s7-8 7-13a7 7 0 0 0-7-7zm0 9.5A2.5 2.5 0 1 1 12 6.5a2.5 2.5 0 0 1 0 5z"/>',
    "check": '<path d="M5 12.5 10 17 19 7" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>',
    "chev": '<path d="M15 5 8 12l7 7" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>',
    "slider": '<path d="M4 7h10M18 7h2M4 17h4M12 17h8" stroke="currentColor" stroke-width="2" stroke-linecap="round"/><circle cx="16" cy="7" r="2.4"/><circle cx="10" cy="17" r="2.4"/>',
    "compass": '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="2"/><path d="M12 5l3 8-3-1.5L9 13z"/>',
    "clock": '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="2"/><path d="M12 7v5l3 2" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>',
    "haptic": '<path d="M9 5h6v14H9z" fill="none" stroke="currentColor" stroke-width="2"/><path d="M5 9v6M19 9v6M2.5 10.5v3M21.5 10.5v3" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>',
    "bookmark": '<path d="M6 3h12v18l-6-4-6 4z" fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round"/>',
    "text": '<path d="M4 6h10M9 6v13M14 11h6M17 11v8" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"/>',
}


def icon(name: str, size: int = 22) -> str:
    return f'<svg viewBox="0 0 24 24" width="{size}" height="{size}" fill="currentColor" aria-hidden="true">{ICON[name]}</svg>'


SKIES = {  # proposal: banner sky follows the prayer period, all from the approved palette family
    "default": ("#234F40", "#799481", "#D9C9AA"),
    "fajr": ("#1E3B30", "#5E7E68", "#C9B99A"),
    "duha": ("#5E8A70", "#B9CBB8", "#EFE8D6"),
    "asr": ("#3F6B55", "#9DB29E", "#E2D3B2"),
    "maghrib": ("#294936", "#8C8A62", "#D9B98A"),
    "isha": ("#10241B", "#1E3B30", "#2D4938"),
}


def sky(name="default", height=150, stars=False):
    a, b, c = SKIES[name]
    svg = theme.skyline_svg().replace("#234F40\"/><stop offset=\".55\" stop-color=\"#799481\"/><stop offset=\"1\" stop-color=\"#D9C9AA",
                                      f"{a}\"/><stop offset=\".55\" stop-color=\"{b}\"/><stop offset=\"1\" stop-color=\"{c}")
    svg = svg.replace('id="sky"', f'id="sky-{name}"').replace("url(#sky)", f"url(#sky-{name})")
    svg = svg.replace('id="glow"', f'id="glow-{name}"').replace("url(#glow)", f"url(#glow-{name})")
    svg = svg.replace('id="shade"', f'id="shade-{name}"').replace("url(#shade)", f"url(#shade-{name})")
    if stars:
        dots = "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#F7F5EC" opacity=".8"/>'
                       for x, y, r in [(40, 22, 1.2), (90, 40, .9), (150, 18, 1.1), (230, 30, .8), (300, 16, 1.2), (350, 44, .9), (270, 58, .7)])
        svg = svg.replace("</defs>", "</defs>" + "", 1).replace('fill-opacity=".78">', 'fill-opacity=".78">', 1)
        svg = svg.replace("<g fill=", dots + "<g fill=", 1)
    return f'<div class="sky" style="height:{height}px;width:100%">{svg}</div>'


CSS = """
@font-face { font-family: KFGQPC; src: url(%FONT%) format('truetype'); }
:root { --forest:#294936; --forest-deep:#234F40; --sage:#799481; --sage-soft:#E4EDE5; --ivory:#F8F6EF; --cream:#FFFDF8;
        --sand:#D9C9AA; --ink:#243F31; --muted:#5E7262; --line:rgba(121,148,129,.18); }
* { box-sizing: border-box; }
body { margin:0; background:#ECEAE2; font-family:"Segoe UI", Tahoma, sans-serif; color:var(--ink); }
.board { padding:36px 44px 40px; }
.board > h1 { margin:0 0 4px; font-size:34px; color:var(--forest); }
.board > .sub { margin:0 0 26px; color:var(--muted); font-size:17px; }
.cols { display:flex; gap:34px; align-items:flex-start; justify-content:center; }
.col { display:flex; flex-direction:column; align-items:center; gap:12px; }
.tag { font-weight:800; font-size:18px; padding:4px 16px; border-radius:999px; }
.tag.before { background:#E7E2D6; color:#6B5B3A; } .tag.after { background:var(--forest); color:#fff; }
.phone { width:390px; height:844px; border-radius:52px; border:11px solid #1C2A22; background:var(--ivory); overflow:hidden; position:relative;
         box-shadow:0 18px 40px rgba(36,63,49,.18); }
.phone img.shot { width:100%; display:block; }
.status { height:46px; display:flex; justify-content:space-between; align-items:center; padding:0 30px; font-weight:700; font-size:16px; direction:ltr; }
.scr { padding:0 14px; }
.sky { position:relative; border-radius:23px; overflow:hidden; }
.sky svg { position:absolute; inset:0; width:100%; height:100%; }
.over { position:absolute; inset:0; padding:16px 18px; color:#fff; text-shadow:0 1px 4px rgba(0,0,0,.3); }
.over h2 { margin:0; font-size:27px; font-weight:800; }
.chip { display:inline-flex; gap:6px; align-items:center; background:rgba(255,255,255,.18); border:1px solid rgba(255,255,255,.25);
        border-radius:999px; padding:3px 10px; font-size:13px; text-shadow:none; color:#fff; }
.card { background:var(--cream); border:1px solid var(--line); border-radius:20px; padding:14px 16px; box-shadow:0 2px 10px rgba(36,63,49,.05); }
.muted { color:var(--muted); } .small { font-size:13px; } .b { font-weight:800; }
.tabbar { position:absolute; left:12px; right:12px; bottom:14px; height:66px; border-radius:33px; background:rgba(255,253,248,.92);
          box-shadow:0 6px 24px rgba(36,63,49,.14); display:flex; justify-content:space-around; align-items:center; direction:rtl; }
.tabbar div { display:flex; flex-direction:column; align-items:center; font-size:11px; gap:2px; color:var(--ink); padding:6px 10px; border-radius:22px; }
.tabbar div.on { background:var(--sage-soft); color:var(--forest); font-weight:700; }
.demo { position:absolute; top:52px; left:16px; background:#FFF4D6; color:#6B4E00; font-size:11px; font-weight:800; padding:2px 8px; border-radius:8px; z-index:5; }
.notes { width:430px; display:flex; flex-direction:column; gap:12px; }
.note { background:#fff; border-radius:18px; padding:14px 18px; border:1px solid var(--line); }
.note b.n { display:inline-flex; width:28px; height:28px; border-radius:50%; background:var(--forest); color:#fff; align-items:center;
            justify-content:center; margin-left:8px; font-size:15px; }
.note h3 { display:inline; font-size:18px; margin:0; } .note p { margin:6px 0 0; font-size:15px; line-height:1.7; color:#3C5446; }
.ring { position:relative; }
.ring > svg { transform:rotate(-90deg); }
.ring .c { position:absolute; inset:0; display:flex; flex-direction:column; align-items:center; justify-content:center; }
.strip { display:flex; justify-content:space-between; gap:4px; }
.strip > div { flex:1; text-align:center; padding:8px 0; border-radius:14px; font-size:13px; }
.strip .now { background:var(--forest); color:#fff; }
.strip .done { color:var(--muted); }
.timeline { position:relative; padding-right:22px; }
.timeline:before { content:""; position:absolute; right:7px; top:14px; bottom:14px; width:2px; background:var(--sage-soft); }
.trow { display:flex; align-items:center; gap:10px; padding:9px 10px; border-radius:14px; position:relative; }
.trow:before { content:""; position:absolute; right:-20px; width:12px; height:12px; border-radius:50%; background:var(--sage); border:2px solid var(--cream); }
.trow.now { background:var(--sage-soft); } .trow.now:before { background:var(--forest); box-shadow:0 0 0 4px rgba(41,73,54,.15); }
.trow.past:before { background:#B9C7BC; }
.toggle { margin-right:auto; display:flex; align-items:center; gap:6px; font-size:13px; color:var(--muted); }
.dot { width:26px; height:26px; border-radius:50%; border:2px solid #A9B8AC; display:flex; align-items:center; justify-content:center; }
.dot.on { background:var(--forest); border-color:var(--forest); color:#fff; }
.quran { font-family:KFGQPC; font-size:27px; line-height:2.15; text-align:justify; text-align-last:center; color:#1F3A2C; }
.frames { display:flex; gap:16px; align-items:stretch; }
.frame { width:220px; background:#fff; border-radius:20px; border:1px solid var(--line); padding:14px; display:flex; flex-direction:column; gap:10px; align-items:center; }
.frame .cap { font-size:13px; color:var(--muted); text-align:center; line-height:1.6; }
.arrow { align-self:center; color:var(--sage); font-size:30px; }
.row-title { font-size:21px; font-weight:800; color:var(--forest); margin:22px 0 10px; }
"""


def page(title, sub, body, width=1500):
    css = CSS.replace("%FONT%", FONT)
    return (f'<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><style>{css}'
            f'body{{width:{width}px}}</style></head><body><div class="board"><h1>{title}</h1><p class="sub">{sub}</p>'
            f'{body}</div></body></html>')


def phone(inner, tab=None, demo=True):
    tabs = [("house", "الرئيسية"), ("book", "القرآن"), ("hands", "الأذكار"), ("moon", "الصلاة"), ("grid", "المزيد")]
    bar = ""
    if tab is not None:
        bar = '<div class="tabbar">' + "".join(
            f'<div class="{"on" if i == tab else ""}">{icon(n, 24)}<span>{t}</span></div>' for i, (n, t) in enumerate(tabs)) + "</div>"
    badge = '<div class="demo">بيانات توضيحية</div>' if demo else ""
    return (f'<div class="phone">{badge}<div class="status"><span>9:41</span><span>●●● ▮</span></div>'
            f'<div class="scr">{inner}</div>{bar}</div>')


def shot(name):
    return f'<div class="phone"><img class="shot" src="{b64(SHOTS / name, "image/png")}"></div>'


def notes(items):
    return '<div class="notes">' + "".join(
        f'<div class="note"><b class="n">{arabic(i)}</b><h3>{t}</h3><p>{p}</p></div>' for i, (t, p) in enumerate(items, 1)) + "</div>"


def ring(pct, size=86, stroke=8, inner=""):
    r = (size - stroke) / 2
    c = 2 * 3.14159 * r
    return (f'<div class="ring" style="width:{size}px;height:{size}px"><svg width="{size}" height="{size}">'
            f'<circle cx="{size/2}" cy="{size/2}" r="{r}" fill="none" stroke="#E4EDE5" stroke-width="{stroke}"/>'
            f'<circle cx="{size/2}" cy="{size/2}" r="{r}" fill="none" stroke="#294936" stroke-width="{stroke}" stroke-linecap="round" '
            f'stroke-dasharray="{c*pct:.1f} {c:.1f}"/></svg><div class="c">{inner}</div></div>')


# ---------- Board 1: Home ----------
home_after = phone(f"""
  <div style="position:relative">
    {sky("asr", 178)}
    <div class="over">
      <div style="display:flex;justify-content:space-between;align-items:flex-start">
        <div><div style="font-size:15px;opacity:.95">الاثنين ١٥ جمادى الأولى ١٤٤٨ هـ</div>
             <div class="chip" style="margin-top:8px">{icon("pin",14)} الرياض</div></div>
      </div>
    </div>
  </div>
  <div class="card" style="margin:-58px 10px 0;position:relative;display:flex;gap:14px;align-items:center">
    {ring(.72, 92, 8, '<span class="small muted">بعد</span><span class="b" style="font-size:20px">٤٢ د</span>')}
    <div style="flex:1"><div class="muted small">الصلاة القادمة</div>
      <div class="b" style="font-size:30px;color:var(--forest);line-height:1.2">العصر</div>
      <div style="font-size:18px">٣:١٢ م</div><div class="small muted">الإقامة ٣:٣٢ م</div></div>
    <div style="align-self:flex-start;color:var(--forest);background:var(--sage-soft);border-radius:50%;width:40px;height:40px;display:flex;align-items:center;justify-content:center">{icon("bell",20)}</div>
  </div>
  <div class="card" style="margin-top:12px;padding:10px">
    <div class="strip">
      <div class="done">الفجر<br>٤:٤٦ {icon("check",12)}</div><div class="done">الشروق<br>٦:٠٢</div>
      <div class="done">الظهر<br>١١:٤١ {icon("check",12)}</div><div class="now b">العصر<br>٣:١٢</div>
      <div>المغرب<br>٥:٢٧</div><div>العشاء<br>٦:٥٧</div></div>
  </div>
  <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:8px;margin-top:12px">
    {''.join(f'<div class="card" style="padding:10px 4px;text-align:center;color:var(--forest)">{icon(i,26)}<div style="font-size:13px;color:var(--ink)">{t}</div></div>' for i,t in [("book","القرآن"),("hands","الأذكار"),("clock","المواقيت"),("compass","القبلة")])}
  </div>
  <div class="card" style="margin-top:12px;display:flex;align-items:center;gap:14px">
    {ring(50/604, 64, 7, '<span class="small b">٥٠</span>')}
    <div style="flex:1"><div class="muted small">متابعة القراءة</div><div class="b" style="font-size:18px">آل عمران · آية ١</div>
      <div class="small muted">الصفحة ٥٠ · الختمة ٤٩ من ٦٠٤</div></div>
    <div style="color:var(--muted)">{icon("chev",20)}</div>
  </div>
""", tab=0)
board1 = page("١. الرئيسية: الصلاة القادمة في القلب",
              "قبل: لقطة حقيقية من التطبيق (Phase 05) · بعد: مقترح بالهوية المعتمدة وبيانات توضيحية",
              f'''<div class="cols">{notes([
                  ("عدّاد بحلقة تقدّم", "الحلقة تمتلئ من الصلاة السابقة إلى القادمة، والعدّ التنازلي يتحرك أرقامه بنعومة. يُغني عن رسم المسجد المكرر داخل البطاقة."),
                  ("الإقامة تحت الأذان", "إن فعّل المستخدم الإقامة تظهر بجانب وقت الصلاة مباشرة."),
                  ("شريط اليوم يتكلم", "الصلاة القادمة مميزة بلون الغابة، وما أُدّي يحمل علامة ✓ صغيرة، وما مضى باهت."),
                  ("المدينة شارة في البانر", "شارة «📍 الرياض» قابلة للضغط لتغيير المدينة، بدل زر القائمة (☰) غير الواضح."),
                  ("الختمة مع القراءة", "حلقة صغيرة لتقدّم الختمة داخل بطاقة «متابعة القراءة» بدل بطاقة منفصلة."),
              ])}<div class="col"><span class="tag after">بعد (مقترح)</span>{home_after}</div>
              <div class="col"><span class="tag before">قبل (حقيقي)</span>{shot("01-home.png")}</div></div>''')

# ---------- Board 2: Prayer ----------
rows = [("الفجر", "٤:٤٦ ص", "past", True), ("الشروق", "٦:٠٢ ص", "past", None), ("الظهر", "١١:٤١ ص", "past", True),
        ("العصر", "٣:١٢ م", "now", False), ("المغرب", "٥:٢٧ م", "", False), ("العشاء", "٦:٥٧ م", "", False)]
tl = "".join(
    f'<div class="trow {cls}"><div style="flex:1"><div class="b" style="font-size:17px">{n}'
    f'{" <span class=small style=color:var(--forest)>· القادمة بعد ٤٢ د</span>" if cls=="now" else ""}</div>'
    f'<div class="small muted">{t}</div></div>'
    + ("" if done is None else f'<div class="toggle">{"أُدّيت" if done else ""}<div class="dot {"on" if done else ""}">{icon("check",14) if done else ""}</div></div>')
    + "</div>" for n, t, cls, done in rows)
prayer_after = phone(f"""
  <div style="position:relative">{sky("asr", 128)}
    <div class="over"><h2>الصلاة</h2>
      <div style="display:flex;gap:6px;margin-top:6px;flex-wrap:wrap"><span class="chip">{icon("pin",13)} الرياض</span>
      <span class="chip">أم القرى</span><span class="chip">{icon("slider",13)} الإعدادات</span></div></div></div>
  <div class="card" style="margin-top:12px;display:flex;justify-content:space-between;align-items:center">
    <div><div class="muted small">الصلاة القادمة</div><div class="b" style="font-size:24px;color:var(--forest)">العصر · ٣:١٢ م</div></div>
    <div style="text-align:center"><div class="b" style="font-size:24px;direction:ltr">٤٢:١٥</div><div class="small muted">دقيقة متبقية</div></div>
  </div>
  <div style="display:flex;justify-content:space-between;align-items:baseline;margin:16px 6px 8px">
    <div class="b" style="font-size:19px">مواقيت اليوم</div><div class="small muted">أُدّيت ٢ من ٥</div></div>
  <div class="card timeline" style="padding:10px 12px 10px 10px">{tl}</div>
  <div class="card" style="margin-top:12px;display:flex;gap:12px;align-items:center;color:var(--forest)">{icon("compass",26)}
    <div style="color:var(--ink)"><div class="b">القبلة</div><div class="small muted">قريبًا: بوصلة حيّة على حساسات الجهاز</div></div></div>
""", tab=3)
board2 = page("٢. تبويب الصلاة: خط زمني واحد بدل ست بطاقات",
              "قبل: لقطة حقيقية (Phase 05، قبل إعدادات المرحلة 06) · بعد: مقترح",
              f'''<div class="cols">{notes([
                  ("خط زمني لليوم", "المواقيت الست في بطاقة واحدة على خط عمودي: ما مضى باهت، والحالية مميزة، والقادمة واضحة. اليوم كله في شاشة واحدة بلا تمرير طويل."),
                  ("«أُدّيت» بجانب كل صلاة", "زر دائري يمتلئ بعلامة ✓ مع اهتزاز خفيف. الشروق بلا زر لأنه ليس صلاة."),
                  ("عدّاد بالثواني هنا فقط", "تبويب الصلاة يعرض الساعات والدقائق والثواني، والرئيسية تكتفي بالدقائق."),
                  ("إعدادات في شارات", "المدينة وطريقة الحساب والإعدادات شارات داخل البانر، فيصغر البانر وتظهر المواقيت أعلى الشاشة."),
              ])}<div class="col"><span class="tag after">بعد (مقترح)</span>{prayer_after}</div>
              <div class="col"><span class="tag before">قبل (حقيقي)</span>{shot("04-prayer.png")}</div></div>''')

# ---------- Board 3: Quran + reader ----------
verses = "".join(f'<span>{display(v)} </span>' for v in VERSES[:4])
reader_after = phone(f"""
  <div style="display:flex;justify-content:space-between;align-items:center;padding:4px 4px 10px;color:var(--forest)">
    <div style="transform:scaleX(-1)">{icon("chev",22)}</div>
    <div style="text-align:center"><div class="b" style="font-size:15px">سورة {SURA}</div><div class="small muted">الجزء ١ · الصفحة ٢</div></div>
    <div style="display:flex;gap:10px">{icon("text",22)}{icon("bookmark",22)}</div></div>
  <div style="border:1.5px solid var(--sand);border-radius:16px;padding:6px;text-align:center;background:linear-gradient(90deg,#F2EBDD,#FBF8F1,#F2EBDD)">
    <span class="quran" style="font-size:24px;line-height:1.6">سُورَةُ {SURA}</span></div>
  <div class="quran" style="text-align:center;font-size:24px;line-height:2">{display(db.execute("select uthmani from verse where sura=1 and aya=1").fetchone()[0]).split(" \u2060")[0]}</div>
  <div class="quran" style="padding:0 6px">{verses}</div>
  <div style="position:absolute;left:24px;right:24px;bottom:22px">
    <div style="height:4px;background:var(--sage-soft);border-radius:4px"><div style="width:2%;height:4px;background:var(--forest);border-radius:4px;margin-right:0"></div></div>
    <div class="small muted" style="text-align:center;margin-top:6px">٢ / ٦٠٤ · اسحب للصفحة التالية</div></div>
""", tab=None, demo=False)
board3 = page("٣. القراءة: وضع قراءة هادئ بلا تشتيت",
              "قبل: لقطة حقيقية لصفحة القارئ · بعد: مقترح بالنص الرسمي نفسه من قاعدة بيانات التطبيق وخط المجمع",
              f'''<div class="cols">{notes([
                  ("إخفاء شريط التبويب أثناء القراءة", "الشريط العائم يغطي آخر سطر من الآيات في اللقطة الحالية. في القارئ يختفي، ويعود بلمسة أو بالرجوع."),
                  ("تقليب الصفحات بالسحب", "سحب أفقي من اليمين إلى اليسار كالمصحف الورقي، مع حركة انزلاق ناعمة ومؤشر تقدّم رفيع أسفل الشاشة."),
                  ("رقم الآية لا ينفصل", "في اللقطة الحالية يقع رقم الآية ٢ وحده في سطر. هذا مُصلح في المرحلة 06 (Word Joiner)، وينتظر اختبار CI."),
                  ("أدوات بسيطة", "علامة مرجعية وحجم الخط فقط في الأعلى، واسم السورة والجزء في المنتصف."),
              ])}<div class="col"><span class="tag after">بعد (مقترح)</span>{reader_after}</div>
              <div class="col"><span class="tag before">قبل (حقيقي)</span>{shot("11-quran-reader-page-2.png")}</div></div>''')

# ---------- Board 4: Motion ----------
def frame(content, cap):
    return f'<div class="frame">{content}<div class="cap">{cap}</div></div>'


arrow = '<div class="arrow">←</div>'
dot_row = lambda inner: f'<div style="display:flex;align-items:center;gap:10px;font-size:18px" class="b">العصر {inner}</div>'
f1 = frame(dot_row('<div class="dot"></div>'), "الضغط على «أُدّيت»")
f2 = frame(dot_row('<div class="dot" style="border-color:var(--forest);transform:scale(1.15)"><span style="color:var(--forest)">' + icon("check", 14) + '</span></div>'), "تُرسم علامة ✓ وينبض الزر قليلًا")
f3 = frame(dot_row('<div class="dot on">' + icon("check", 14) + '</div>') + f'<div style="color:var(--sage)">{icon("haptic",22)}</div>', "يمتلئ الزر + اهتزاز «نجاح» خفيف")
g1 = frame('<div class="b" style="font-size:34px;direction:ltr">٤٢:<span style="opacity:.35">١٥</span></div>', "تتحرك الأرقام المتغيّرة فقط")
g2 = frame('<div class="b" style="font-size:34px;line-height:1"><span style="display:inline-block;transform:translateY(-8px);opacity:.4">١٥</span></div><div class="b" style="font-size:34px;line-height:1;margin-top:-6px"><span style="display:inline-block;transform:translateY(6px)">١٤</span></div>', "الرقم الجديد ينزلق من الأعلى")
g3 = frame(f'<div style="display:flex;gap:8px;align-items:center">{ring(.72,70,7,"")}<span style="font-size:22px">←</span>{ring(1,70,7,icon("check",22))}</div>', "عند دخول الوقت: تكتمل الحلقة وتنتقل للصلاة التالية")
h1 = frame(ring(49/604, 90, 9, '<span class="b">٤٩</span>'), "تأكيد إتمام الصفحة ٥٠")
h2 = frame(ring(50/604, 90, 9, '<span class="b" style="color:var(--forest)">٥٠</span>'), "الحلقة تتقدم بنعومة والرقم يتحرك")
h3 = frame('<div class="b" style="color:var(--forest);font-size:18px;text-align:center">بارك الله لك<br><span class="small muted">٥٠ من ٦٠٤ صفحة</span></div>', "رسالة لطيفة بلا ألعاب نارية")
skies = "".join(frame(sky(n, 92, stars=(n == "isha")), cap) for n, cap in
                  [("fajr", "الفجر"), ("duha", "الضحى"), ("asr", "العصر"), ("maghrib", "المغرب"), ("isha", "العشاء والليل")])
board4 = page("٤. الحركة والانتقالات: هادئة وذات معنى",
              "إطارات ثابتة توضّح الحركة المقترحة · كل الحركات تتوقف تلقائيًا عند تفعيل «تقليل الحركة» في iOS",
              f'''<div class="row-title">أ. «أُدّيت»: علامة تُرسم + اهتزاز خفيف</div><div class="frames">{f1}{arrow}{f2}{arrow}{f3}</div>
              <div class="row-title">ب. العدّ التنازلي: أرقام تنزلق بدل القفز</div><div class="frames">{g1}{arrow}{g2}{arrow}{g3}</div>
              <div class="row-title">ج. تقدّم الختمة: حلقة تتقدّم ورسالة هادئة</div><div class="frames">{h1}{arrow}{h2}{arrow}{h3}</div>
              <div class="row-title">د. سماء البانر تتغيّر مع وقت الصلاة (من لوحة الألوان المعتمدة نفسها)</div><div class="frames">{skies}</div>''',
              width=1500)

def render_all():
  for name, html in [("01-home", board1), ("02-prayer", board2), ("03-reader", board3), ("04-motion", board4)]:
      path = OUT / f"{name}.html"
      path.write_text(html, encoding="utf-8")
      height = 1150 if name != "04-motion" else 1300
      png = OUT / f"{name}.png"
      subprocess.run([CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                      f"--window-size=1500,{height}", f"--screenshot={png}", path.as_uri()], check=True,
                     capture_output=True, timeout=120)
      print("rendered", png.name, png.stat().st_size)


if __name__ == "__main__":
    render_all()
