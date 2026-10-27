"""WAQAR motion proposals as real videos. Each scene is HTML/CSS with keyframe animations; every frame is the
same page with all animations paused at time t (negative delay). Chrome renders a sheet of frames, Pillow cuts
them, ffmpeg encodes an MP4 that plays on iPhone. ILLUSTRATIVE data only; Quran text comes from the bundled DB.
"""
import math
import re
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

REPO, OUT = Path(sys.argv[1]), Path(sys.argv[2])
SCENES = sys.argv[3:]
sys.argv = [sys.argv[0], str(REPO), str(OUT)]
sys.path.insert(0, str(Path(__file__).parent))
import build_mockups as M  # noqa: E402

FPS = 24
DSF = 2                      # device scale factor (crisp video)
TILE_W, TILE_H = 452, 906    # phone 412x866 + 20px margin
COLS = 4
WORK = OUT / "_frames"
EASE = "cubic-bezier(.25,.8,.25,1)"


def kf(name, D, stops, ease=EASE):
    parts = []
    for t, css in stops:
        pct = max(0.0, min(100.0, t / D * 100))
        parts.append(f"{pct:.3f}% {{ {css}; animation-timing-function: {ease}; }}")
    return f"@keyframes {name} {{ {' '.join(parts)} }}"


def anim(name, D):
    return f"animation:{name} {D}s linear both"


def tap(name, D, t0, size=46):
    """A translucent fingertip that presses at t0 (centered in its positioned parent)."""
    css = kf(name, D, [(0, "opacity:0;transform:translate(50%,-50%) scale(.6)"), (t0 - .25, "opacity:0;transform:translate(50%,-50%) scale(.6)"),
                       (t0, "opacity:.85;transform:translate(50%,-50%) scale(.85)"), (t0 + .12, "opacity:.9;transform:translate(50%,-50%) scale(.75)"),
                       (t0 + .45, "opacity:0;transform:translate(50%,-50%) scale(1.5)"), (D, "opacity:0;transform:translate(50%,-50%) scale(1.5)")])
    el = (f'<span style="position:absolute;right:50%;top:50%;width:{size}px;height:{size}px;border-radius:50%;'
          f'background:rgba(41,73,54,.22);border:2px solid rgba(255,255,255,.9);box-shadow:0 2px 10px rgba(0,0,0,.18);'
          f'pointer-events:none;z-index:20;{anim(name, D)}"></span>')
    return css, el


TABS = [("house", "الرئيسية"), ("book", "القرآن"), ("hands", "الأذكار"), ("moon", "الصلاة"), ("grid", "المزيد")]


def tabbar(active, extra_style=""):
    return ('<div class="tabbar" style="' + extra_style + '">' + "".join(
        f'<div class="{"on" if i == active else ""}">{M.icon(n, 24)}<span>{t}</span></div>' for i, (n, t) in enumerate(TABS)) + "</div>")


def shell(layers, caption, demo=True):
    badge = '<div class="demo" style="top:auto;bottom:96px">بيانات توضيحية</div>' if demo == "bottom" else ('<div class="demo">بيانات توضيحية</div>' if demo else "")
    return (f'<div class="phone">{badge}'
            f'<div class="status" style="position:relative;z-index:30"><span>9:41</span><span>●●● ▮</span></div>{layers}</div>'
            f'<div class="cap2">{caption}</div>')


EXTRA_CSS = """
body { width:auto; background:#ECEAE2; }
.sheet { display:grid; grid-template-columns: repeat(%COLS%, %TW%px); }
.tile { width:%TW%px; height:%TH%px; padding:10px 20px 30px; position:relative; overflow:hidden; }
.tile * { animation-play-state: paused !important; animation-delay: calc(var(--t) * -1s) !important; }
.phone { margin:0 auto; }
.layer { position:absolute; left:0; right:0; top:46px; bottom:0; padding:0 14px; background:var(--ivory); }
.cap2 { position:absolute; left:0; right:0; bottom:4px; text-align:center; font-size:15px; font-weight:800; color:var(--forest); }
.roll { display:inline-block; position:relative; overflow:hidden; vertical-align:bottom; }
.roll > span { display:block; }
.roll > span + span { position:absolute; inset:0; }
.front svg { position:absolute; inset:0; width:100%; height:100%; }
"""


def page(css, tiles_html):
    base = M.CSS.replace("%FONT%", M.FONT)
    extra = EXTRA_CSS.replace("%COLS%", str(COLS)).replace("%TW%", str(TILE_W)).replace("%TH%", str(TILE_H))
    return (f'<!doctype html><html lang="ar" dir="rtl"><head><meta charset="utf-8"><style>{base}{extra}{css}</style></head>'
            f'<body><div class="sheet">{tiles_html}</div></body></html>')


def render(name, D, css, body, hold=0.6):
    frames = int(D * FPS)
    work = WORK / name
    shutil.rmtree(work, ignore_errors=True)
    work.mkdir(parents=True)
    per = COLS * 4
    index = 0
    for start in range(0, frames, per):
        ts = [i / FPS for i in range(start, min(frames, start + per))]
        tiles = "".join(f'<div class="tile" style="--t:{t:.4f}">{body}</div>' for t in ts)
        html = work / f"sheet{start:04d}.html"
        html.write_text(page(css, tiles), encoding="utf-8")
        rows = math.ceil(len(ts) / COLS)
        png = work / f"sheet{start:04d}.png"
        subprocess.run([M.CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", f"--force-device-scale-factor={DSF}",
                        f"--window-size={COLS * TILE_W},{rows * TILE_H}", "--virtual-time-budget=2000",
                        f"--screenshot={png}", html.as_uri()], check=True, capture_output=True, timeout=180)
        sheet = Image.open(png).convert("RGB")
        for k in range(len(ts)):
            x, y = (k % COLS) * TILE_W * DSF, (k // COLS) * TILE_H * DSF
            sheet.crop((x, y, x + TILE_W * DSF, y + TILE_H * DSF)).save(work / f"f{index:04d}.png")
            index += 1
    for extra in range(int(hold * FPS)):            # hold the last frame a moment
        shutil.copy(work / f"f{index - 1:04d}.png", work / f"f{index + extra:04d}.png")
    mp4 = OUT / f"{name}.mp4"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", str(work / "f%04d.png"),
                    "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "18", "-preset", "slow", "-movflags", "+faststart",
                    str(mp4)], check=True)
    Image.open(work / f"f{int(frames * .6):04d}.png").save(OUT / f"{name}-poster.png")
    print("video", mp4.name, round(mp4.stat().st_size / 1e6, 2), "MB", frames, "frames")


def roll(name, D, t0, old, new, h=1.35, direction=1, dur=.35):
    """Old text slides out, new slides in (like SwiftUI .contentTransition(.numericText()))."""
    y = 100 * direction
    c1 = kf(name + "o", D, [(0, "transform:translateY(0);opacity:1"), (t0, "transform:translateY(0);opacity:1"),
                            (t0 + dur, f"transform:translateY({y}%);opacity:0"), (D, f"transform:translateY({y}%);opacity:0")])
    c2 = kf(name + "n", D, [(0, f"transform:translateY({-y}%);opacity:0"), (t0, f"transform:translateY({-y}%);opacity:0"),
                            (t0 + dur, "transform:translateY(0);opacity:1"), (D, "transform:translateY(0);opacity:1")])
    el = (f'<span class="roll" style="height:{h}em"><span style="{anim(name + "o", D)}">{old}</span>'
          f'<span style="{anim(name + "n", D)}">{new}</span></span>')
    return c1 + c2, el


def ring_anim(name, D, size, stroke, stops, inner=""):
    r = (size - stroke) / 2
    c = 2 * math.pi * r
    css = kf(name, D, [(t, f"stroke-dashoffset:{c * (1 - p):.2f}") for t, p in stops])
    el = (f'<div class="ring" style="width:{size}px;height:{size}px"><svg width="{size}" height="{size}">'
          f'<circle cx="{size/2}" cy="{size/2}" r="{r}" fill="none" stroke="#E4EDE5" stroke-width="{stroke}"/>'
          f'<circle cx="{size/2}" cy="{size/2}" r="{r}" fill="none" stroke="#294936" stroke-width="{stroke}" stroke-linecap="round" '
          f'stroke-dasharray="{c:.2f}" style="{anim(name, D)}"/></svg><div class="c">{inner}</div></div>')
    return css, el


def fade(name, D, stops):
    return kf(name, D, [(t, f"opacity:{o}") for t, o in stops])


# ============ Scene 1: Prayer tab, tap «أُدّيت» on Asr ============
def scene_prayer():
    D = 3.6
    css = []
    t_tap = 1.0
    c, tap_el = tap("tp1", D, t_tap)
    css.append(c)
    css.append(kf("dot1", D, [(0, "transform:scale(1);border-color:#A9B8AC;background:transparent"),
                              (t_tap, "transform:scale(1);border-color:#A9B8AC;background:transparent"),
                              (t_tap + .12, "transform:scale(.88);border-color:#294936;background:transparent"),
                              (t_tap + .32, "transform:scale(1.18);border-color:#294936;background:#294936"),
                              (t_tap + .55, "transform:scale(1);border-color:#294936;background:#294936"),
                              (D, "transform:scale(1);border-color:#294936;background:#294936")]))
    css.append(kf("chk1", D, [(0, "stroke-dashoffset:22"), (t_tap + .2, "stroke-dashoffset:22"), (t_tap + .5, "stroke-dashoffset:0"), (D, "stroke-dashoffset:0")]))
    css.append(fade("lbl1", D, [(0, 0), (t_tap + .3, 0), (t_tap + .55, 1), (D, 1)]))
    css.append(kf("hap1", D, [(0, "opacity:0;transform:scale(.6)"), (t_tap + .25, "opacity:0;transform:scale(.6)"),
                              (t_tap + .35, "opacity:1;transform:scale(1.1)"), (t_tap + .9, "opacity:0;transform:scale(1.3)"), (D, "opacity:0")]))
    c, count_el = roll("cnt", D, t_tap + .45, "٢", "٣")
    css.append(c)
    check = ('<svg viewBox="0 0 24 24" width="15" height="15"><path d="M5 12.5 10 17 19 7" fill="none" stroke="#fff" stroke-width="2.8" '
             f'stroke-linecap="round" stroke-linejoin="round" stroke-dasharray="22" style="{anim("chk1", D)}"/></svg>')
    rows = [("الفجر", "٤:٤٦ ص", "past", True), ("الشروق", "٦:٠٢ ص", "past", None), ("الظهر", "١١:٤١ ص", "past", True),
            ("العصر", "٣:١٢ م", "now", "anim"), ("المغرب", "٥:٢٧ م", "", False), ("العشاء", "٦:٥٧ م", "", False)]
    html_rows = ""
    for n, t, cls, done in rows:
        if done is None:
            toggle = ""
        elif done == "anim":
            toggle = (f'<div class="toggle"><span style="{anim("lbl1", D)}">أُدّيت</span>'
                      f'<span style="position:relative;display:inline-flex"><span class="dot" style="{anim("dot1", D)}">{check}</span>{tap_el}</span>'
                      '</div>')
        else:
            toggle = f'<div class="toggle">{"أُدّيت" if done else ""}<div class="dot {"on" if done else ""}">{M.icon("check", 14) if done else ""}</div></div>'
        sub = ' <span class="small" style="color:var(--forest)">· القادمة بعد ٤٢ د</span>' if cls == "now" else ""
        html_rows += (f'<div class="trow {cls}"><div style="flex:1"><div class="b" style="font-size:17px">{n}{sub}</div>'
                      f'<div class="small muted">{t}</div></div>{toggle}</div>')
    layer = f"""<div class="layer">
      <div style="position:relative">{M.sky("asr", 118)}
        <div class="over"><h2>الصلاة</h2><div style="display:flex;gap:6px;margin-top:6px"><span class="chip">{M.icon("pin",13)} الرياض</span><span class="chip">أم القرى</span></div></div></div>
      <div style="display:flex;justify-content:space-between;align-items:baseline;margin:16px 6px 8px">
        <div class="b" style="font-size:19px">مواقيت اليوم</div><div class="small muted">أُدّيت {count_el} من ٥</div></div>
      <div class="card timeline" style="padding:10px 12px 10px 10px">{html_rows}</div></div>{tabbar(3)}"""
    render("01-prayer-performed", D, "".join(css), shell(layer, "تسجيل «أُدّيت»: علامة تُرسم والزر ينبض والعدد يتحدّث (بدون اهتزاز)"))


def hms(seconds):
    """Countdown text h:mm:ss in Arabic-Indic digits (decision D6)."""
    h, rest = divmod(int(seconds), 3600)
    m, s = divmod(rest, 60)
    return M.arabic(f"{h}:{m:02d}:{s:02d}")


def ticker(name, D, timeline, dur=.32):
    """Per-character rolling counter: only the digits that change slide (like .contentTransition(.numericText(countsDown: true))).
    timeline = [(t, text), ...] with texts of equal length, sorted by t."""
    width = len(timeline[0][1])
    css, cols = [], []
    for pos in range(width):
        segments = []                      # (start, char) runs for this column
        for t, text in timeline:
            if not segments or segments[-1][1] != text[pos]:
                segments.append((t, text[pos]))
        spans = []
        for k, (start, char) in enumerate(segments):
            end = segments[k + 1][0] if k + 1 < len(segments) else None
            stops = []
            if k == 0:
                stops.append((0, "transform:translateY(0);opacity:1"))
            else:
                stops += [(0, "transform:translateY(-100%);opacity:0"), (start, "transform:translateY(-100%);opacity:0"),
                          (start + dur, "transform:translateY(0);opacity:1")]
            if end is not None:
                stops += [(end, "transform:translateY(0);opacity:1"), (end + dur, "transform:translateY(100%);opacity:0"),
                          (D, "transform:translateY(100%);opacity:0")]
            else:
                stops.append((D, "transform:translateY(0);opacity:1"))
            key = f"{name}{pos}x{k}"
            css.append(kf(key, D, stops))
            spans.append(f'<span style="position:absolute;inset:0;text-align:center;{anim(key, D)}">{char}</span>')
        narrow = timeline[0][1][pos] == ":"
        cols.append(f'<span style="position:relative;display:inline-block;overflow:hidden;height:1.3em;'
                    f'width:{".3em" if narrow else ".62em"};vertical-align:bottom">{"".join(spans)}</span>')
    return "".join(css), f'<span style="direction:ltr;display:inline-block;white-space:nowrap">{"".join(cols)}</span>'


# ============ Scene 2: Home, live h:mm:ss countdown, then Maghrib arrives ============
def scene_home():
    T = 5.0                     # Asr -> Maghrib at 5 s (real-time seconds before and after)
    D = 9.0
    css = []
    before = [(float(i), hms(5 - i)) for i in range(0, 6)]                      # 0:00:05 ... 0:00:00
    after = [(T + .45 + i, hms(2 * 3600 + 15 * 60 - i)) for i in range(0, int(D - T))]   # 2:15:00, 2:14:59, ...
    c, tickA = ticker("ta", D, before)
    css.append(c)
    c, tickB = ticker("tb", D, after)
    css.append(c)
    css.append(fade("mA", D, [(0, 1), (T + .2, 1), (T + .4, 0), (D, 0)]))
    css.append(fade("mB", D, [(0, 0), (T + .3, 0), (T + .55, 1), (D, 1)]))
    asr_len, mag_len = 42 * 60 + 5, 2 * 3600 + 15 * 60      # illustrative period lengths (seconds)
    c, ring_el = ring_anim("rg", D, 112, 8, [(0, 1 - 5 / asr_len), (T, 1), (T + .25, 1), (T + .45, 0), (D, (D - T - .45) / mag_len)],
                           inner=(f'<span class="small muted">متبقٍّ</span>'
                                  f'<span style="position:relative;display:block;height:1.35em;width:96px;text-align:center">'
                                  f'<span class="b" style="font-size:19px;position:absolute;inset:0;{anim("mA", D)}">{tickA}</span>'
                                  f'<span class="b" style="font-size:19px;position:absolute;inset:0;{anim("mB", D)}">{tickB}</span></span>'
                                  f'<span class="small muted" style="font-size:10px;direction:ltr;unicode-bidi:isolate">س : د : ث</span>'))
    css.append(c)
    css.append(kf("pulse", D, [(0, "transform:scale(1)"), (T - .05, "transform:scale(1)"), (T + .15, "transform:scale(1.08)"), (T + .45, "transform:scale(1)"), (D, "transform:scale(1)")]))
    css.append(kf("nameA", D, [(0, "opacity:1;transform:translateY(0)"), (T + .15, "opacity:1;transform:translateY(0)"), (T + .5, "opacity:0;transform:translateY(-14px)"), (D, "opacity:0;transform:translateY(-14px)")]))
    css.append(kf("nameB", D, [(0, "opacity:0;transform:translateY(14px)"), (T + .25, "opacity:0;transform:translateY(14px)"), (T + .65, "opacity:1;transform:translateY(0)"), (D, "opacity:1;transform:translateY(0)")]))
    css.append(kf("pill", D, [(0, "right:calc(3 * (100% / 6))"), (T + .3, "right:calc(3 * (100% / 6))"), (T + .75, "right:calc(4 * (100% / 6))"), (D, "right:calc(4 * (100% / 6))")]))
    css.append(kf("asrTxt", D, [(0, "color:#fff"), (T + .35, "color:#fff"), (T + .65, "color:#243F31"), (D, "color:#243F31")]))
    css.append(kf("magTxt", D, [(0, "color:#243F31"), (T + .4, "color:#243F31"), (T + .7, "color:#fff"), (D, "color:#fff")]))
    css.append(fade("skyB", D, [(0, 0), (T + .2, 0), (T + 1.4, 1), (D, 1)]))
    cells = [("الفجر", "٤:٤٦ ✓", ""), ("الشروق", "٦:٠٢", ""), ("الظهر", "١١:٤١ ✓", ""), ("العصر", "٣:١٢", "asrTxt"), ("المغرب", "٥:٢٧", "magTxt"), ("العشاء", "٦:٥٧", "")]
    strip = "".join(f'<div style="flex:1;text-align:center;padding:8px 0;font-size:13px;position:relative;z-index:1;{anim(a, D) if a else ""}">{n}<br>{t}</div>' for n, t, a in cells)
    layer = f"""<div class="layer">
      <div style="position:relative;height:178px">
        <div style="position:absolute;inset:0">{M.sky("asr", 178)}</div>
        <div style="position:absolute;inset:0;{anim("skyB", D)}">{M.sky("maghrib", 178)}</div>
        <div class="over"><div style="font-size:15px">الاثنين ١٥ جمادى الأولى ١٤٤٨ هـ</div><div class="chip" style="margin-top:8px">{M.icon("pin",14)} الرياض</div></div>
      </div>
      <div class="card" style="margin:-58px 10px 0;position:relative;display:flex;gap:12px;align-items:center">
        <div style="{anim("pulse", D)}">{ring_el}</div>
        <div style="flex:1;position:relative;height:96px">
          <div style="position:absolute;inset:0;{anim("nameA", D)}"><div class="muted small">الصلاة القادمة</div>
            <div class="b" style="font-size:30px;color:var(--forest);line-height:1.2">العصر</div><div style="font-size:18px">٣:١٢ م</div></div>
          <div style="position:absolute;inset:0;{anim("nameB", D)}"><div class="muted small">الصلاة القادمة</div>
            <div class="b" style="font-size:30px;color:var(--forest);line-height:1.2">المغرب</div><div style="font-size:18px">٥:٢٧ م</div></div>
        </div>
        <div style="align-self:flex-start;color:var(--forest);background:var(--sage-soft);border-radius:50%;width:40px;height:40px;display:flex;align-items:center;justify-content:center">{M.icon("bell",20)}</div>
      </div>
      <div class="card" style="margin-top:12px;padding:10px">
        <div style="position:relative;display:flex">
          <div style="position:absolute;top:0;bottom:0;width:calc(100% / 6);background:var(--forest);border-radius:14px;{anim("pill", D)}"></div>{strip}</div></div>
      <div style="display:grid;grid-template-columns:repeat(4,1fr);gap:8px;margin-top:12px">
        {''.join(f'<div class="card" style="padding:10px 4px;text-align:center;color:var(--forest)">{M.icon(i,26)}<div style="font-size:13px;color:var(--ink)">{t}</div></div>' for i,t in [("book","القرآن"),("hands","الأذكار"),("clock","المواقيت"),("compass","القبلة")])}
      </div></div>{tabbar(0)}"""
    render("02-home-next-prayer", D, "".join(css), shell(layer, "عدّاد حيّ بالساعات والدقائق والثواني · عند دخول المغرب يبدأ العدّ من ٢:١٥:٠٠"))


# ============ Scene 3: Quran tab -> reader, page swipe ============
def scene_reader():
    D = 6.4
    css = []
    t_tap, t_push = .9, 1.05
    c, tap_el = tap("tp3", D, t_tap, 56)
    css.append(c)
    css.append(kf("qOut", D, [(0, "transform:translateX(0);filter:brightness(1)"), (t_push, "transform:translateX(0);filter:brightness(1)"),
                              (t_push + .5, "transform:translateX(30%);filter:brightness(.9)"), (D, "transform:translateX(30%);filter:brightness(.9)")]))
    css.append(kf("rIn", D, [(0, "transform:translateX(-100%)"), (t_push, "transform:translateX(-100%)"), (t_push + .5, "transform:translateX(0)"), (D, "transform:translateX(0)")]))
    css.append(kf("tabOut", D, [(0, "transform:translateY(0);opacity:1"), (t_push + .1, "transform:translateY(0);opacity:1"), (t_push + .45, "transform:translateY(110px);opacity:0"), (D, "transform:translateY(110px);opacity:0")]))
    t_sw = 3.2
    css.append(kf("p2", D, [(0, "transform:translateX(0)"), (t_sw, "transform:translateX(0)"), (t_sw + .55, "transform:translateX(105%)"), (D, "transform:translateX(105%)")]))
    css.append(kf("p3", D, [(0, "transform:translateX(-105%)"), (t_sw, "transform:translateX(-105%)"), (t_sw + .55, "transform:translateX(0)"), (D, "transform:translateX(0)")]))
    css.append(kf("finger", D, [(0, "opacity:0;left:12%"), (t_sw - .2, "opacity:0;left:12%"), (t_sw - .05, "opacity:.9;left:14%"),
                                (t_sw + .45, "opacity:.9;left:70%"), (t_sw + .6, "opacity:0;left:76%"), (D, "opacity:0;left:76%")]))
    css.append(kf("prog", D, [(0, "width:.33%"), (t_sw + .3, "width:.33%"), (t_sw + .7, "width:.5%"), (D, "width:.5%")]))
    c, pg_roll = roll("pg", D, t_sw + .3, "٢", "٣")
    css.append(c)
    c, pg_roll2 = roll("pgb", D, t_sw + .3, "٢", "٣")
    css.append(c)
    v2 = "".join(f"<span>{M.display(v)} </span>" for v in M.VERSES[:4])
    v3 = "".join(f"<span>{M.display(r[0])} </span>" for r in M.db.execute("select uthmani from verse where page=3 order by sura, aya limit 4"))
    basmala = M.display(M.db.execute("select uthmani from verse where sura=1 and aya=1").fetchone()[0]).split(" ⁠")[0]
    page2 = f"""<div style="position:absolute;inset:0;padding:0 6px;{anim("p2", D)}">
        <div style="border:1.5px solid var(--sand);border-radius:16px;padding:6px;text-align:center;background:linear-gradient(90deg,#F2EBDD,#FBF8F1,#F2EBDD)">
          <span class="quran" style="font-size:22px;line-height:1.6">سُورَةُ {M.SURA}</span></div>
        <div class="quran" style="text-align:center;font-size:22px;line-height:2">{basmala}</div>
        <div class="quran" style="font-size:25px">{v2}</div></div>"""
    page3 = f"""<div style="position:absolute;inset:0;padding:0 6px;{anim("p3", D)}"><div class="quran" style="font-size:25px">{v3}</div></div>"""
    reader = f"""<div class="layer" style="z-index:3;box-shadow:0 0 30px rgba(0,0,0,.12);{anim("rIn", D)}">
      <div style="display:flex;justify-content:space-between;align-items:center;padding:4px 4px 10px;color:var(--forest)">
        <div style="transform:scaleX(-1)">{M.icon("chev",22)}</div>
        <div style="text-align:center"><div class="b" style="font-size:15px">سورة {M.SURA}</div><div class="small muted">الجزء ١ · الصفحة {pg_roll}</div></div>
        <div style="display:flex;gap:10px">{M.icon("text",22)}{M.icon("bookmark",22)}</div></div>
      <div style="position:relative;height:600px;overflow:hidden">{page2}{page3}
        <span style="position:absolute;top:45%;width:46px;height:46px;border-radius:50%;background:rgba(41,73,54,.22);border:2px solid #fff;z-index:9;{anim("finger", D)}"></span></div>
      <div style="position:absolute;left:24px;right:24px;bottom:22px">
        <div style="height:4px;background:var(--sage-soft);border-radius:4px"><div style="height:4px;background:var(--forest);border-radius:4px;{anim("prog", D)}"></div></div>
        <div class="small muted" style="text-align:center;margin-top:6px">{pg_roll2} / ٦٠٤</div></div></div>"""
    quran_tab = f"""<div class="layer" style="{anim("qOut", D)}">
      <div style="position:relative">{M.sky("default", 118)}<div class="over"><h2>القرآن الكريم</h2><div style="font-size:14px">رواية حفص عن عاصم</div></div></div>
      <div class="card" style="margin-top:14px;position:relative;display:flex;gap:14px;align-items:center">
        {M.ring(1/604, 70, 7, '<span class="small b">٢</span>')}
        <div style="flex:1"><div class="muted small">متابعة القراءة</div><div class="b" style="font-size:20px">سورة {M.SURA}</div>
          <div class="small muted">الصفحة ٢ · الآية ١</div>
          <div style="margin-top:8px;display:inline-block;background:var(--forest);color:#fff;border-radius:999px;padding:4px 14px;font-size:14px;position:relative">تابع القراءة{tap_el}</div></div></div>
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:10px;margin-top:12px">
        <div class="card" style="text-align:center;color:var(--forest)">{M.icon("book",24)}<div style="color:var(--ink)">فهرس السور</div></div>
        <div class="card" style="text-align:center;color:var(--forest)">{M.icon("text",24)}<div style="color:var(--ink)">البحث</div></div></div>
      <div class="card" style="margin-top:12px"><div class="b">العلامات المرجعية</div><div class="small muted">لا توجد علامات بعد.</div></div>
      </div>"""
    layers = quran_tab + reader + tabbar(1, anim("tabOut", D))
    render("03-quran-reader", D, "".join(css), shell(layers, "فتح القارئ: يختفي شريط التبويب · ثم سحب للصفحة التالية كالمصحف", demo="bottom"))


# ============ Scene 5 (v2): the sun rises and sets with the city's real times ============
def skyline_front():
    """The approved skyline without its sky: minarets, dome and ground only (the sun passes behind them)."""
    svg = M.theme.skyline_svg()
    svg = svg.replace('<rect width="400" height="150" fill="url(#sky)"/>', "")
    svg = re.sub(r'<circle cx="[^"]+" cy="[^"]+" r="[^"]+" fill="url\(#glow\)"/>', "", svg)
    svg = svg.replace('<rect width="400" height="150" fill="url(#shade)"/>', "")
    return svg


def scene_sky():
    D = 12.0
    start, end = 4.0, 20.5                       # simulated clock hours shown in the video
    to_t = lambda hour: (hour - start) / (end - start) * D
    sunrise, sunset = 6 + 2 / 60, 17 + 27 / 60   # illustrative Riyadh times (sunset = Maghrib)
    times = [("الفجر", 4 + 46 / 60), ("الشروق", sunrise), ("الظهر", 11 + 41 / 60), ("العصر", 15 + 12 / 60),
             ("المغرب", sunset), ("العشاء", 18 + 57 / 60)]
    css = []

    # sun path: rises at the right (east), highest at Dhuhr, sets at the left (west); hidden below the horizon
    stops = []
    for k in range(0, 61):
        hour = start + (end - start) * k / 60
        s = (hour - sunrise) / (sunset - sunrise)
        x = 88 - 76 * s                              # % from the left of the banner
        y = 86 - 46 * math.sin(math.pi * max(0.0, min(1.0, s))) if 0 <= s <= 1 else 115
        if s < 0:
            x = 88
        if s > 1:
            x = 12
        stops.append((to_t(hour), f"left:{x:.2f}%;top:{y:.2f}%"))
    css.append(kf("sun", D, stops, ease="linear"))
    # sun colour: warm near the horizon, pale at noon
    css.append(kf("sunc", D, [(0, "background:#F2C77B"), (to_t(sunrise + .8), "background:#FFF4D6"),
                              (to_t(sunset - 1.2), "background:#FFF4D6"), (to_t(sunset), "background:#F0B067"), (D, "background:#F0B067")], ease="linear"))
    # sky layers (all from the approved palette family)
    layers = [("isha", [(0, 1), (to_t(4.6), 1), (to_t(5.4), 0), (to_t(18.4), 0), (to_t(19.3), 1), (D, 1)]),
              ("fajr", [(0, 0), (to_t(4.6), 0), (to_t(5.4), 1), (to_t(6.4), 1), (to_t(7.2), 0), (D, 0)]),
              ("duha", [(0, 0), (to_t(6.4), 0), (to_t(7.2), 1), (to_t(14.3), 1), (to_t(15.3), 0), (D, 0)]),
              ("asr", [(0, 0), (to_t(14.3), 0), (to_t(15.3), 1), (to_t(16.6), 1), (to_t(17.2), 0), (D, 0)]),
              ("maghrib", [(0, 0), (to_t(16.6), 0), (to_t(17.2), 1), (to_t(18.4), 1), (to_t(19.3), 0), (D, 0)])]
    sky_html = ""
    for name, op in layers:
        css.append(fade(f"sk{name}", D, op))
        a, b, c = M.SKIES[name]
        sky_html += (f'<div style="position:absolute;inset:0;background:linear-gradient({a},{b} 55%,{c});'
                     f'{anim("sk" + name, D)}"></div>')
    css.append(fade("stars", D, [(0, 1), (to_t(4.8), 1), (to_t(5.6), 0), (to_t(18.6), 0), (to_t(19.4), 1), (D, 1)]))
    css.append(kf("moon", D, [(0, "opacity:1;top:22%"), (to_t(4.8), "opacity:1;top:22%"), (to_t(5.6), "opacity:0;top:30%"),
                              (to_t(18.7), "opacity:0;top:30%"), (to_t(19.5), "opacity:1;top:22%"), (D, "opacity:1;top:22%")]))
    stars = "".join(f'<span style="position:absolute;left:{x}%;top:{y}%;width:{r}px;height:{r}px;border-radius:50%;background:#F7F5EC"></span>'
                    for x, y, r in [(8, 14, 2), (22, 30, 1.5), (35, 10, 2), (52, 22, 1.5), (61, 8, 2), (70, 34, 1.5), (80, 16, 2), (92, 28, 1.5), (46, 40, 1.2)])
    # the current-prayer chip and a simulated clock
    chips, clock = "", ""
    bounds = times + [("الليل", end + 1)]
    pre = ("الليل", start)
    seq = [pre] + times
    for i, (label, hour) in enumerate(seq):
        nxt = seq[i + 1][1] if i + 1 < len(seq) else end + 1
        a, b = to_t(hour), to_t(nxt)
        op = [(0, 1 if a <= 0 else 0)]
        if a > 0:
            op += [(a - .15, 0), (a + .15, 1)]
        if b < D:
            op += [(b - .15, 1), (b + .15, 0), (D, 0)]
        else:
            op += [(D, 1)]
        css.append(fade(f"chip{i}", D, op))
        chips += f'<span class="chip" style="position:absolute;top:0;right:0;white-space:nowrap;{anim(f"chip{i}", D)}">{label if label != "الليل" else "قبل الفجر"}</span>'
    steps = int((end - start) * 4)
    for k in range(steps + 1):
        hour = start + k / 4
        h, m = int(hour), int(round((hour % 1) * 60))
        suffix = "ص" if h < 12 else "م"
        h12 = h if h <= 12 else h - 12
        a = to_t(hour)
        b = to_t(hour + .25)
        op = [(0, 1 if k == 0 else 0)]
        if k > 0:
            op += [(a - .02, 0), (a, 1)]
        op += [(b - .02, 1), (b, 0), (D, 0)] if k < steps else [(D, 1)]
        css.append(kf(f"clk{k}", D, [(t, f"opacity:{o}") for t, o in op], ease="steps(1,end)"))
        clock += f'<span style="position:absolute;inset:0;{anim(f"clk{k}", D)}">{M.arabic(f"{h12}:{m:02d}")} {suffix}</span>'
    rows = "".join(f'<div style="display:flex;justify-content:space-between;padding:6px 2px;border-bottom:1px solid var(--line)"><span>{n}</span>'
                   f'<span class="muted">{M.arabic(f"{int(h) if h < 13 else int(h) - 12}:{int(round((h % 1) * 60)):02d}")} {"ص" if h < 12 else "م"}</span></div>'
                   for n, h in times)
    banner = f"""<div style="position:relative;height:210px;border-radius:23px;overflow:hidden">
        {sky_html}
        <div style="position:absolute;inset:0;{anim("stars", D)}">{stars}</div>
        <div style="position:absolute;left:14%;width:22px;height:22px;border-radius:50%;box-shadow:-6px 3px 0 0 #F7F5EC;{anim("moon", D)}"></div>
        <div style="position:absolute;width:30px;height:30px;margin:-15px 0 0 -15px;border-radius:50%;
             box-shadow:0 0 18px 8px rgba(255,236,190,.55),0 0 50px 22px rgba(255,236,190,.25);{anim("sun", D)}">
          <div style="width:100%;height:100%;border-radius:50%;{anim("sunc", D)}"></div></div>
        <div class="front" style="position:absolute;inset:0">{skyline_front()}</div>
        <div class="over"><div style="font-size:15px">الاثنين ١٥ جمادى الأولى ١٤٤٨ هـ</div>
          <div style="position:relative;height:28px;margin-top:8px">{chips}</div></div>
      </div>"""
    layer = f"""<div class="layer">{banner}
      <div class="card" style="margin-top:14px;display:flex;justify-content:space-between;align-items:center">
        <div><div class="muted small">الوقت (مُسرَّع للتوضيح)</div><div class="b" style="font-size:26px;position:relative;height:1.4em;width:150px">{clock}</div></div>
        <div style="text-align:left" class="small muted">الشمس تتبع شروق<br>وغروب مدينتك</div></div>
      <div class="card" style="margin-top:12px;font-size:15px">{rows}</div>
      </div>{tabbar(0)}"""
    render("05-sky-through-the-day", D, "".join(css),
           shell(layer, "الشمس تشرق عند الشروق وتغرب عند المغرب حسب أوقات مدينتك · قمر ونجوم ليلًا (مُسرَّع)"))


# ============ Scene 4 (v2): completing the whole Quran, owner's message ============
OWNER_KHATM_MESSAGE = "مبارك عليك ختم القرآن، جعله الله شاهداً لك لا عليك، ونوراً في قلبك ودربك"


def scene_khatma():
    D = 7.0
    css = []
    t1, t2 = .9, 2.3
    c, tap1 = tap("tk1", D, t1)
    css.append(c)
    c, tap2 = tap("tk2", D, t2, 52)
    css.append(c)
    css.append(kf("dim", D, [(0, "opacity:0"), (t1 + .1, "opacity:0"), (t1 + .4, "opacity:1"), (t2 + .1, "opacity:1"), (t2 + .4, "opacity:0"), (D, "opacity:0")]))
    css.append(kf("sheet", D, [(0, "transform:translateY(110%)"), (t1 + .1, "transform:translateY(110%)"), (t1 + .45, "transform:translateY(0)"),
                               (t2 + .1, "transform:translateY(0)"), (t2 + .45, "transform:translateY(110%)"), (D, "transform:translateY(110%)")]))
    c, ring_el = ring_anim("kr", D, 132, 11, [(0, 603 / 604), (t2 + .45, 603 / 604), (t2 + 1.2, 1), (D, 1)])
    css.append(c)
    c, num = roll("kn", D, t2 + .55, "٦٠٣", "٦٠٤")
    css.append(c)
    css.append(kf("glow", D, [(0, "box-shadow:0 0 0 0 rgba(41,73,54,0)"), (t2 + 1.1, "box-shadow:0 0 0 0 rgba(41,73,54,0)"),
                              (t2 + 1.6, "box-shadow:0 0 0 14px rgba(41,73,54,.12)"), (t2 + 2.3, "box-shadow:0 0 0 22px rgba(41,73,54,0)"), (D, "box-shadow:0 0 0 22px rgba(41,73,54,0)")]))
    css.append(kf("msg", D, [(0, "opacity:0;transform:translateY(10px)"), (t2 + 1.5, "opacity:0;transform:translateY(10px)"),
                             (t2 + 2.2, "opacity:1;transform:translateY(0)"), (D, "opacity:1;transform:translateY(0)")]))
    css.append(kf("btn", D, [(0, "opacity:1"), (t2 + .5, "opacity:1"), (t2 + .9, "opacity:0;transform:scale(.96)"), (D, "opacity:0")]))
    ring_with = ring_el.replace('<div class="c"></div>',
                                f'<div class="c"><span class="b" style="font-size:28px">{num}</span><span class="small muted">من ٦٠٤</span></div>')
    layer = f"""<div class="layer">
      <div style="position:relative">{M.sky("default", 118)}<div class="over"><h2>القرآن الكريم</h2></div></div>
      <div class="b" style="font-size:19px;margin:16px 6px 8px">تقدّم الختمة</div>
      <div class="card" style="display:flex;flex-direction:column;align-items:center;gap:12px;padding:22px 18px;position:relative">
        <div style="border-radius:50%;{anim("glow", D)}">{ring_with}</div>
        <div style="position:relative;width:100%;min-height:120px">
          <div style="position:absolute;inset:0;display:flex;flex-direction:column;gap:8px;{anim("btn", D)}">
            <div style="text-align:center;background:var(--forest);color:#fff;border-radius:14px;padding:10px;position:relative">أتممت الصفحة ٦٠٤{tap1}</div>
            <div class="small muted" style="text-align:center">لا تُحسب صفحة إلا بتأكيدك</div></div>
          <div style="position:absolute;inset:0;text-align:center;{anim("msg", D)}">
            <div style="color:var(--sand);font-size:20px;letter-spacing:4px">✦ ✦ ✦</div>
            <div class="b" style="color:var(--forest);font-size:19px;line-height:1.9">{OWNER_KHATM_MESSAGE}</div></div>
        </div></div></div>
      <div style="position:absolute;inset:0;background:rgba(20,30,25,.35);z-index:25;{anim("dim", D)}"></div>
      <div style="position:absolute;left:10px;right:10px;bottom:10px;z-index:26;{anim("sheet", D)}">
        <div style="background:rgba(255,253,248,.97);border-radius:16px;text-align:center;overflow:hidden">
          <div class="small muted" style="padding:14px 16px 10px">هل أتممت قراءة الصفحة ٦٠٤ بالفعل؟</div>
          <div style="border-top:1px solid #ddd;padding:14px;color:var(--forest);font-size:18px;position:relative">نعم، أتممت قراءتها{tap2}</div></div>
        <div style="background:#fff;border-radius:16px;text-align:center;padding:14px;margin-top:8px;font-weight:800;color:var(--forest);font-size:18px">إلغاء</div></div>
      {tabbar(1)}"""
    render("04-khatma-confirm", D, "".join(css),
           shell(layer, "إتمام الصفحة ٦٠٤: الحلقة تكتمل ثم رسالة ختم القرآن (نص المالك) · الصفحات العادية بلا رسالة"))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    only = SCENES or ["prayer", "home", "reader", "khatma", "sky"]
    for key in only:
        {"prayer": scene_prayer, "home": scene_home, "reader": scene_reader, "khatma": scene_khatma, "sky": scene_sky}[key]()
