#!/usr/bin/env python3
"""D267: the data the panel's «المساعد» and «الأسماء» pages read, made from the app's own files.

    python3 docs/backend/panel-tools/build_data.py

Writes docs/backend/panel-site/assistant/app.json (the app's words, adhkar, reciters, widgets, …), names/verses.json (the
mushaf's words by surah and ayah, only shown and never edited), names/names.json (the bundled list) and
names/t/NN.webp (small photos). Run it again after any of those change in the app.
"""
import json, re, shutil, sqlite3
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
CORE = ROOT / "android/core/src/main/kotlin/com/saudux/waqar/core"
APP = ROOT / "android/app/src/main"
RES = ROOT / "progressive/phase-08/WaqarXcodeStarter/App/Resources"
SITE = ROOT / "docs/backend/panel-site"


def dump(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(path.relative_to(ROOT), path.stat().st_size // 1024, "KB")


def rows(source, pattern):
    found = re.findall(pattern, source.read_text(encoding="utf-8"), re.M)
    assert found, (source, pattern)
    return [dict(id=i, name=n) for i, n in found]


panel = json.loads((SITE / "panel-data.json").read_text(encoding="utf-8"))
look = (CORE / "PanelLook.kt").read_text(encoding="utf-8")
choices = (CORE / "PanelChoices.kt").read_text(encoding="utf-8")
tokens = {n: ["#" + c for c in (a, b, o)] for n, a, b, o in
          re.findall(r'"(\w+)" to Triple\(0x(\w{6}), 0x(\w{6}), 0x(\w{6})\)', look)}
assert len(tokens) == 14
con = sqlite3.connect(f"file:{RES}/Quran/waqar_hafs.sqlite?mode=ro", uri=True)
surahs, verses = [], []
for sura, name in con.execute("select sura, min(sura_name_ar) from verse group by sura order by sura"):
    surahs.append(name.strip())
    # The number at the end of each verse is drawn by the page itself.
    verses.append([re.sub(r"[\s\u06dd\u0660-\u0669\u2060\u00a0]+$", "", t) for t, in
                   con.execute("select uthmani from verse where sura=? order by aya", (sura,))])
assert len(verses) == 114 and sum(map(len, verses)) == 6236

dump(SITE / "assistant/app.json", dict(
    words=json.loads((APP / "assets/lang/en.json").read_text(encoding="utf-8")),
    adhkar=panel["adhkar"], sections=panel["sections"], share=panel["share"], daily=panel["daily"],
    surahs=surahs, ayahs=[len(v) for v in verses],
    reciters=rows(CORE / "Audio.kt", r'val \w+ = Reciter\("(\w+)", "([^"]+)"\)'),
    widgets=rows(CORE / "WidgetCatalog.kt", r'WidgetEntry\("(\w+)", "\w+", "([^"]+)"'),
    templates=rows(APP / "kotlin/com/saudux/waqar/ui/share/ShareTemplates.kt", r'ShareTemplate\("([\w-]+)", "([^"]+)"'),
    fonts=rows(APP / "kotlin/com/saudux/waqar/ui/share/ShareFont.kt", r'^    [A-Z_]+\("(\w+)", "([^"]+)", '),
    tokens=tokens, parts=re.findall(r'[A-Z_]+\("([a-z]+\.[a-z_]+)"\)', look),
    numbers={i: [float(o), float(a), float(b)] for i, o, a, b in
             re.findall(r'[A-Z_]+\("(\w+)", ([\d.]+), ([\d.]+)\.\.([\d.]+)\)', choices)},
))
dump(SITE / "names/verses.json", verses)
names = json.loads((RES / "Names/waqar_names.json").read_text(encoding="utf-8"))
dump(SITE / "names/names.json", names)
thumbs = SITE / "names/t"
thumbs.mkdir(parents=True, exist_ok=True)
for name in names["names"]:
    image = Image.open(RES / "Names" / (name["photo"] + ".webp")).convert("RGB")
    image.resize((330, round(330 * image.height / image.width)), Image.LANCZOS).save(thumbs / f"{name['id']}.webp", quality=62, method=6)
print("photos", sum(f.stat().st_size for f in thumbs.iterdir()) // 1024, "KB")
