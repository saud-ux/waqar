#!/usr/bin/env python3
"""The «اسم اليوم» widget's own sample (Widgets/NameSample): what the phone's widget list shows before the app has been
opened. One name of the bundled list, its shortest verse read from the bundled mushaf, and its photo cut for each size
as WaqarNameWidgetContent.Shape. `--check` only compares the words with the mushaf and the list. Needs Pillow to build."""
import json, sqlite3, sys
from pathlib import Path

STARTER = Path(__file__).resolve().parents[1] / "WaqarXcodeStarter"
RES, OUT = STARTER / "App/Resources", STARTER / "Widgets/NameSample"
NAME = "الودود"
SHAPES = {"small": (480, 480), "medium": (1000, 470), "large": (800, 838)}

name = next(n for n in json.loads((RES / "Names/waqar_names.json").read_text(encoding="utf-8"))["names"] if n["name"] == NAME)
con = sqlite3.connect(f"file:{RES}/Quran/waqar_hafs.sqlite?mode=ro", uri=True)
verses = [(con.execute("select uthmani from verse where sura=? and aya=?", (v["surah"], v["ayah"])).fetchone()[0], v["surah"], v["ayah"]) for v in name["verses"]]
text, surah, ayah = min(verses, key=lambda v: len(v[0]))
sample = {"day": "", "name": name["name"], "latin": name["latin"], "verse": text, "place": f"البروج {ayah}",
          "tint": int(name["tint"].lstrip("#"), 16), "photo": "waqar_name_sample"}
assert surah == 85, "the surah's name above is al-Buruj's"
words = OUT / "waqar_name_sample.json"

if "--check" in sys.argv:
    missing = [s for s in SHAPES if not (OUT / f"waqar_name_sample.{s}.jpg").exists()]
    sys.exit("the sample differs from the mushaf or the list" if json.loads(words.read_text(encoding="utf-8")) != sample or missing else 0)

from PIL import Image
OUT.mkdir(exist_ok=True)
words.write_text(json.dumps(sample, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
photo = Image.open(next((RES / "Names").rglob(name["photo"] + ".webp"))).convert("RGB")
for shape, (w, h) in SHAPES.items():
    k = max(w / photo.width, h / photo.height)
    big = photo.resize((round(photo.width * k), round(photo.height * k)), Image.LANCZOS)
    x, y = (big.width - w) // 2, (big.height - h) // 2
    big.crop((x, y, x + w, y + h)).save(OUT / f"waqar_name_sample.{shape}.jpg", quality=86, optimize=True)
