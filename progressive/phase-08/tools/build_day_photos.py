#!/usr/bin/env python3
"""D293: what the «آية اليوم» and «حديث اليوم» widgets carry (Widgets/DayPhotos): the photos of «زاد اليوم» cut for each size as
WaqarNameWidgetContent.Shape, and one hadith of the bundled list, for the phone's widget list before the app has been opened.
`--check` only looks that the photos are there and that the hadith is the list's. Needs Pillow to build."""
import json, sys
from pathlib import Path

STARTER = Path(__file__).resolve().parents[1] / "WaqarXcodeStarter"
RES, OUT = STARTER / "App/Resources", STARTER / "Widgets/DayPhotos"
HADITH = 4717
SHAPES = {"small": (480, 480), "medium": (1000, 470), "large": (800, 838)}
PHOTOS = [f"zad_{look}_{kind}" for look in ("light", "dark", "olive") for kind in ("verse", "hadith")]

hadiths = json.loads((RES / "Hadith/waqar_hadiths.json").read_text(encoding="utf-8"))["hadiths"]
sample = {"day": "", "text": next(h for h in hadiths if h["id"] == HADITH)["quote"]}
words = OUT / "waqar_hadith_sample.json"

if "--check" in sys.argv:
    missing = [p for p in PHOTOS for s in SHAPES if not (OUT / f"{p}.{s}.jpg").exists()]
    sys.exit("a photo is missing, or the sample differs from the list" if missing or json.loads(words.read_text(encoding="utf-8")) != sample else 0)

from PIL import Image
OUT.mkdir(exist_ok=True)
words.write_text(json.dumps(sample, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
for name in PHOTOS:
    photo = Image.open(RES / f"Zad/{name}.webp").convert("RGB")
    for shape, (w, h) in SHAPES.items():
        k = max(w / photo.width, h / photo.height)
        big = photo.resize((round(photo.width * k), round(photo.height * k)), Image.LANCZOS)
        x, y = (big.width - w) // 2, (big.height - h) // 2
        big.crop((x, y, x + w, y + h)).save(OUT / f"{name}.{shape}.jpg", quality=84, optimize=True)
