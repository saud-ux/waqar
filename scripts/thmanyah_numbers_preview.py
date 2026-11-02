#!/usr/bin/env python3
"""Report on the owner's local thmanyah Sans files and render Home number previews.

The font files themselves are licensed for embedding only and are NEVER committed, uploaded or
attached anywhere (font.thmanyah.com/licenses; App/Resources/Fonts/ is git-ignored). This script only
reads them from disk and writes:
  - a report (PostScript name, family, weight, size, SHA-256, digit coverage) to stdout;
  - PNG previews (images rendered from the font, which may be committed) to --out.

Usage (from the repository root):
  pip install fonttools pillow        # Pillow needs libraqm for correct Arabic layout
  python3 scripts/thmanyah_numbers_preview.py
  python3 scripts/thmanyah_numbers_preview.py --report-only

Exit status is 1 when Regular, Medium or Bold is missing or any of them lacks a digit set.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FONTS = ROOT / 'progressive/phase-08/WaqarXcodeStarter/App/Resources/Fonts'
OUT = ROOT / 'docs/design-proposals/2026-11-02/numbers'

ARABIC_DIGITS = [chr(c) for c in range(0x0660, 0x066A)]
WESTERN_DIGITS = [chr(c) for c in range(0x30, 0x3A)]
WEIGHTS = ('regular', 'medium', 'bold')

# Home «أُفق» palette (HomeScreen.swift)
PAGE, CARD, INK, ACCENT = '#F1F5F3', '#FFFFFF', '#16302A', '#2C6A5B'
MUTED = '#5E7A72'

SAMPLES = {
    'arabic': {'countdown': '٠٠:٢٥:١٤', 'times': '٤:٥٠ ٦:١٠ ١١:٤٥ ٢:٥٥ ٥:١٨ ٦:٤٨'.split(), 'percent': '٢٨٪'},
    'western': {'countdown': '00:25:14', 'times': '4:50 6:10 11:45 2:55 5:18 6:48'.split(), 'percent': '28%'},
}


def weight_key(postscript_name: str) -> str | None:
    """Mirror of WaqarBrandFont.weightKey(forPostScriptName:) — keep both in step."""
    lower = postscript_name.lower()
    at = lower.rfind('sans')
    if 'thmanyah' not in lower or at < 0:
        return None
    style = ''.join(ch for ch in lower[at + 4:] if ch not in '-_ ')
    return {'': 'regular', 'regular': 'regular', 'book': 'regular',
            'medium': 'medium', 'bold': 'bold'}.get(style)


def describe(path: Path) -> dict:
    from fontTools.ttLib import TTFont
    font = TTFont(path, lazy=True)
    names = font['name']

    def name(*ids: int) -> str | None:
        for i in ids:
            rec = names.getDebugName(i)
            if rec:
                return rec
        return None

    cmap = font.getBestCmap() or {}
    data = path.read_bytes()
    ps = name(6) or ''
    return {
        'file': path.name,
        'postscript': ps,
        'family': name(16, 1),
        'style': name(17, 2),
        'usWeightClass': font['OS/2'].usWeightClass if 'OS/2' in font else None,
        'version': name(5),
        'bytes': len(data),
        'sha256': hashlib.sha256(data).hexdigest(),
        'arabic_digits': all(ord(d) in cmap for d in ARABIC_DIGITS),
        'western_digits': all(ord(d) in cmap for d in WESTERN_DIGITS),
        'arabic_percent': 0x066A in cmap,
        'tabular_figures': 'GSUB' in font and any(
            fr.FeatureTag == 'tnum' for fr in font['GSUB'].table.FeatureList.FeatureRecord),
        'weight_key': weight_key(ps),
    }


def render(path: Path, weight: str, system: str, out: Path) -> Path:
    from PIL import Image, ImageDraw, ImageFont, features
    layout = ImageFont.Layout.RAQM if features.check('raqm') else ImageFont.Layout.BASIC
    s = SAMPLES[system]
    scale = 3  # @3x, like an iPhone screenshot
    big = ImageFont.truetype(str(path), 28 * 2 * scale, layout_engine=layout)  # countdown, enlarged x2 to judge
    mid = ImageFont.truetype(str(path), 15 * 1.25 * scale, layout_engine=layout)
    small = ImageFont.truetype(str(path), 13 * 1.2 * scale, layout_engine=layout)
    label_font = ImageFont.truetype(str(path), 11 * scale, layout_engine=layout)
    width, height = 390 * scale, 300 * scale
    img = Image.new('RGB', (width, height), PAGE)
    d = ImageDraw.Draw(img)
    m = 16 * scale
    d.rounded_rectangle((m, m, width - m, height - m), radius=22 * scale, fill=CARD)
    kw = {'direction': 'rtl', 'language': 'ar'} if layout == ImageFont.Layout.RAQM else {}
    tnum = {'features': ['tnum']} if layout == ImageFont.Layout.RAQM else {}
    if layout == ImageFont.Layout.BASIC:
        # No bidi without raqm: digit runs already draw left to right, but in an RTL line the Arabic
        # percent sign (U+066A) sits on the left of the number, as iOS shows it.
        s = {**s, 'percent': s['percent'][-1] + s['percent'][:-1] if s['percent'].endswith('٪') else s['percent']}

    label = f'thmanyah Sans · {weight.capitalize()} · {"١٢٣" if system == "arabic" else "123"}'
    d.text((width - 2 * m, 2 * m), label, font=label_font, fill=MUTED, anchor='ra',
           **({'direction': 'ltr'} if kw else {}))
    # Countdown (accent), centred.
    d.text((width / 2, 105 * scale), s['countdown'], font=big, fill=ACCENT, anchor='mm', **kw, **tnum)
    # Six day times, Fajr on the right (RTL).
    inner = width - 4 * m
    step = inner / 6
    for i, t in enumerate(s['times']):
        x = width - 2 * m - step * (i + 0.5)
        d.text((x, 195 * scale), t, font=mid, fill=INK, anchor='mm', **kw, **tnum)
    # Khatma ring with percent.
    cx, cy, r = 2 * m + 28 * scale, 248 * scale, 24 * scale
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline='#DCE7E2', width=5 * scale // 2)
    d.arc((cx - r, cy - r, cx + r, cy + r), start=-90, end=-90 + 360 * 0.28, fill=ACCENT, width=5 * scale // 2)
    d.text((cx, cy), s['percent'], font=small, fill=INK, anchor='mm', **kw, **tnum)
    out.mkdir(parents=True, exist_ok=True)
    target = out / f'home-numbers-{weight}-{system}.png'
    img.save(target, optimize=True)
    return target


def contact_sheet(images: list[Path], out: Path) -> Path:
    from PIL import Image
    tiles = [Image.open(p) for p in images]
    w, h = tiles[0].size
    sheet = Image.new('RGB', (w * 2, h * 3), PAGE)
    for i, tile in enumerate(tiles):  # rows: regular, medium, bold; columns: arabic, western
        sheet.paste(tile, ((i % 2) * w, (i // 2) * h))
    target = out / 'home-numbers-all.png'
    sheet.save(target, optimize=True)
    return target


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('--fonts', type=Path, default=FONTS)
    ap.add_argument('--out', type=Path, default=OUT)
    ap.add_argument('--report-only', action='store_true')
    ap.add_argument('--json', action='store_true', help='print the report as JSON')
    args = ap.parse_args()

    files = sorted(p for p in args.fonts.glob('*') if p.suffix.lower() in {'.otf', '.ttf'})
    if not files:
        print(f'FAIL no .otf/.ttf files in {args.fonts}')
        return 1
    report = [describe(p) for p in files]
    if args.json:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        for r in report:
            print(f"{r['file']}\n  PostScript {r['postscript']} | family {r['family']} | style {r['style']}"
                  f" | weight {r['usWeightClass']} | {r['version']}\n  {r['bytes']:,} bytes"
                  f" ({r['bytes'] / 1024:.1f} KiB) sha256 {r['sha256']}\n  digits ٠–٩ {r['arabic_digits']}"
                  f" | 0–9 {r['western_digits']} | ٪ {r['arabic_percent']} | tnum {r['tabular_figures']}"
                  f" | Home weight {r['weight_key'] or '-'}")

    chosen = {}
    for r, p in zip(report, files):
        if r['weight_key'] and r['weight_key'] not in chosen:
            chosen[r['weight_key']] = (r, p)
    ok = True
    for w in WEIGHTS:
        if w not in chosen:
            print(f'FAIL no thmanyah Sans {w} (the PostScript names above are what WaqarBrandFont matches)')
            ok = False
        elif not (chosen[w][0]['arabic_digits'] and chosen[w][0]['western_digits']):
            print(f'FAIL {chosen[w][0]["file"]} lacks a digit set')
            ok = False
        else:
            print(f'PASS {w}: {chosen[w][0]["postscript"]}')
    if not ok or args.report_only:
        return 0 if ok else 1

    rendered = [render(chosen[w][1], w, system, args.out) for w in WEIGHTS for system in ('arabic', 'western')]
    rendered.append(contact_sheet(rendered, args.out))
    for p in rendered:
        print(f'WROTE {p.relative_to(ROOT) if p.is_relative_to(ROOT) else p}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
