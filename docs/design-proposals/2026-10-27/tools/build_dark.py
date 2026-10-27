"""WAQAR dark-mode proposal board (pictures). Uses the APPROVED darkMode tokens from 05_DESIGN_TOKENS.json
(forestBackground #203A2D, forestSurface #2D4938, textOnDark #F7F5EC, secondaryOnDark #D0DDD1); the accent
#9FC3A9 is a PROPOSAL (lighter sage) because no dark accent is approved yet."""
import subprocess
import sys
from pathlib import Path

REPO, OUT = Path(sys.argv[1]), Path(sys.argv[2])
sys.argv = [sys.argv[0], str(REPO), str(OUT)]
sys.path.insert(0, str(Path(__file__).parent))
import build_mockups as M  # noqa: E402

DARK_CSS = """
.dark { --ivory:#203A2D; --cream:#2D4938; --ink:#F7F5EC; --muted:#D0DDD1; --forest:#9FC3A9; --forest-deep:#203A2D;
        --sage:#A9C2B0; --sage-soft:#3B5A48; --line:rgba(208,221,209,.14); color:#F7F5EC; }
.dark .phone { background:#203A2D; border-color:#0E1A14; }
.dark .status { color:#F7F5EC; }
.dark .tabbar { background:rgba(45,73,56,.94); box-shadow:0 6px 24px rgba(0,0,0,.35); }
.dark .tabbar div { color:#D0DDD1; } .dark .tabbar div.on { background:#3B5A48; color:#F7F5EC; }
.dark .card { box-shadow:none; }
.dark .strip .now { background:#9FC3A9; color:#203A2D; }
.dark .dot { border-color:#6F8C7A; } .dark .dot.on { background:#9FC3A9; border-color:#9FC3A9; color:#203A2D; }
.dark .quran { color:#EDE9DC; }
.dark .sky { filter:brightness(.82) saturate(.9); }
.dark .demo { background:#4A3D1A; color:#FFE7A8; }
.dark .trow:before { border-color:#2D4938; }
"""


def darken(html: str) -> str:
    # owner decision D-1: the countdown shows h:mm:ss (Arabic-Indic digits)
    html = html.replace('<span class="small muted">بعد</span><span class="b" style="font-size:20px">٤٢ د</span>',
                        '<span class="small muted">متبقٍّ</span><span class="b" style="font-size:17px;direction:ltr">٠:٤٢:١٥</span>')
    html = html.replace('<div class="b" style="font-size:24px;direction:ltr">٤٢:١٥</div><div class="small muted">دقيقة متبقية</div>',
                        '<div class="b" style="font-size:24px;direction:ltr">٠:٤٢:١٥</div><div class="small muted">متبقٍّ</div>')
    return (html.replace('stroke="#294936"', 'stroke="#9FC3A9"').replace('stroke="#E4EDE5"', 'stroke="#3B5A48"')
            .replace("background:linear-gradient(90deg,#F2EBDD,#FBF8F1,#F2EBDD)", "background:linear-gradient(90deg,#34503F,#3B5A48,#34503F)"))


def phone_col(label, html):
    return f'<div class="col"><span class="tag after">{label}</span><div class="dark">{darken(html)}</div></div>'


notes = M.notes([
    ("ألوان معتمدة", "الخلفية #203A2D والسطح #2D4938 والنص #F7F5EC والثانوي #D0DDD1، من رموز الوضع الليلي في ملف التصميم المعتمد."),
    ("لون التمييز (مقترح)", "المريمية الفاتحة #9FC3A9 للصلاة القادمة والحلقات والأزرار، لأن أخضر الغابة لا يظهر على خلفية داكنة. يحتاج اعتمادك."),
    ("السماء تبقى", "البانر يحتفظ بسماء الوقت (والشمس حسب الوقت) مع خفض خفيف للسطوع ليلائم الوضع الليلي."),
    ("المصحف", "النص بلون عاجي دافئ #EDE9DC على الخلفية الداكنة، وإطار اسم السورة بدرجات الغابة. خط المجمع كما هو."),
    ("حسب إعداد الجهاز", "يتبع وضع iPhone (فاتح/داكن) تلقائيًا، مع خيار في «المزيد» لتثبيت الفاتح إن رغب المستخدم."),
])
body = (f'<div class="cols">{notes}{phone_col("الرئيسية", M.home_after)}{phone_col("الصلاة", M.prayer_after)}'
        f'{phone_col("القراءة", M.reader_after)}</div>')
html = M.page("٥. الوضع الليلي (مقترح بالصور)", "نفس التصاميم المعتمدة بألوان الوضع الليلي · بيانات توضيحية", body, width=1900)
html = html.replace("</style>", DARK_CSS + "</style>", 1)
path = OUT / "05-dark-mode.html"
path.write_text(html, encoding="utf-8")
png = OUT / "05-dark-mode.png"
subprocess.run([M.CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars", "--force-device-scale-factor=1",
                "--window-size=1900,1120", f"--screenshot={png}", path.as_uri()], check=True, capture_output=True, timeout=120)
print("rendered", png.name, png.stat().st_size)
