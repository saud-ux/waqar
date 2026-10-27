#!/usr/bin/env python3
"""Build the WAQAR Arabic privacy-policy web page from PRIVACY_POLICY_AR.md (the single source of truth).

Usage (from the repository root, any OS; standard library only):

    python -X utf8 docs/app-store/privacy/tools/build_privacy_page.py
        Rebuild privacy-policy-ar.html and site/index.html from the Markdown, then validate them.
        Owner placeholders ([[...]]) stay visible and highlighted.

    python -X utf8 docs/app-store/privacy/tools/build_privacy_page.py \
        --developer-name "..." --email "..." --effective-date "..."
        Write OWNER-CONFIRMED values into the Markdown (any subset; each placeholder is filled once), then rebuild
        and validate. Never pass values the owner has not confirmed. The effective date is filled on publication day.

    python -X utf8 docs/app-store/privacy/tools/build_privacy_page.py --require-final
        Fail unless every placeholder is filled (run this before publishing site/index.html).

The page has no scripts, no web fonts, no cookies and no analytics; a strict Content-Security-Policy is embedded.
"""
import argparse
import html
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
PRIVACY = HERE.parent
SOURCE = PRIVACY / "PRIVACY_POLICY_AR.md"
# Both public pages share one theme. `site/` is exactly what the public waqar-privacy repository serves.
PAGES = [
    {"source": SOURCE, "outputs": [PRIVACY / "privacy-policy-ar.html", PRIVACY / "site" / "index.html"],
     "title": "سياسة الخصوصية", "meta": "تاريخ السريان", "toc": "محتويات السياسة", "rows_section": "٢.",
     "description": "سياسة الخصوصية لتطبيق وقار: البيانات التي يعالجها التطبيق، وأين تُحفظ، ومتى يغادر شيء منها جهازك.",
     "other": ("support.html", "الدعم والتواصل")},
    {"source": PRIVACY / "SUPPORT_AR.md", "outputs": [PRIVACY / "site" / "support.html"],
     "title": "الدعم والتواصل", "meta": "آخر تحديث", "toc": "محتويات الصفحة", "rows_section": None,
     "description": "الدعم والتواصل لتطبيق وقار: أسئلة شائعة وطريقة التواصل مع المطوّر.",
     "other": ("./", "سياسة الخصوصية")},
]
PLACEHOLDERS = {
    "developer_name": "[[اسم_المطوّر]]",
    "email": "[[بريد_التواصل]]",
    "effective_date": "[[تاريخ_السريان]]",
}
ALLOWED_LINK_PREFIXES = ("https://www.apple.com/", "mailto:", "#s", "./", "support.html")

CSS = """
  :root {
    color-scheme: light;               /* the approved WAQAR design is light-only for the first release */
    --forest: #294936;
    --forest-deep: #234F40;
    --sage: #799481;
    --sage-soft: #E4EDE5;
    --ivory: #F8F6EF;
    --cream: #FFFDF8;
    --sand: #D9C9AA;
    --ink: #243F31;
    --muted: #5E7262;   /* a shade darker than the app's #718573 so small body text meets WCAG AA on cream */
    --line: rgba(121, 148, 129, .18);
    --pending-bg: #FFF4D6;
    --pending-ink: #6B4E00;
  }
  * { box-sizing: border-box; }
  html { -webkit-text-size-adjust: 100%; scroll-behavior: smooth; }
  @media (prefers-reduced-motion: reduce) { html { scroll-behavior: auto; } }
  body {
    margin: 0;
    background: var(--ivory);
    color: var(--ink);
    font-family: -apple-system, "SF Arabic", "Geeza Pro", "Noto Naskh Arabic", "Segoe UI", Tahoma, sans-serif;
    font-size: 1.0625rem;
    line-height: 1.85;
  }
  .wrap { max-width: 44rem; margin: 0 auto; padding: max(12px, env(safe-area-inset-top)) 16px 40px; }

  /* Brand row: approved icon + name */
  .brand { display: flex; align-items: center; gap: 12px; margin: 8px 0 14px; }
  .brand .icon { width: 52px; height: 52px; border-radius: 12px; overflow: hidden; flex: none;
                 box-shadow: 0 1px 2px rgba(36, 63, 49, .12), 0 4px 14px rgba(36, 63, 49, .10); }
  .brand .icon svg { display: block; width: 100%; height: 100%; }
  .brand .name { font-size: 1.6rem; font-weight: 800; color: var(--forest); line-height: 1.2; margin: 0; }
  .brand .kind { font-size: .9rem; color: var(--muted); margin: 0; line-height: 1.4; }

  /* WaqarHeaderBanner: skyline, top shade, white title at the leading (right) top corner */
  .banner { position: relative; min-height: 150px; border-radius: 23px; overflow: hidden; margin-bottom: 16px; background: var(--forest-deep); }
  .banner svg { position: absolute; inset: 0; width: 100%; height: 100%; }
  .banner .text { position: relative; padding: 18px 20px; color: #fff; text-shadow: 0 1px 4px rgba(0, 0, 0, .3); }
  .banner h1 { margin: 0; font-size: 1.75rem; font-weight: 800; line-height: 1.3; }
  .banner p { margin: .2rem 0 0; font-size: .95rem; }

  /* Summary: the dark forest card used for featured content in the app */
  .summary { background: var(--forest); color: #fff; border-radius: 20px; padding: 6px 20px; margin-bottom: 16px; }
  .summary p { margin: .75rem 0; }
  .summary strong { color: var(--sand); }
  .summary a { color: #fff; }

  /* Contents (native disclosure, no script) */
  .toc { background: var(--cream); border: 1px solid var(--line); border-radius: 20px; padding: 4px 18px; }
  .toc summary { cursor: pointer; font-weight: 700; color: var(--forest); padding: 10px 0; min-height: 44px; }
  .toc ol { margin: 0 0 12px; padding-inline-start: 1.4rem; list-style: arabic-indic; }  /* decision D6 */
  .toc li { margin: .25rem 0; }

  /* WaqarSectionTitle + WaqarSurface */
  section.block { margin-top: 22px; }
  h2 { font-size: 1.2rem; font-weight: 800; color: var(--ink); margin: 0 4px 8px; line-height: 1.5; scroll-margin-top: 12px; }
  .surface { background: var(--cream); border: 1px solid var(--line); border-radius: 20px; padding: 6px 18px; }
  .surface p, .surface li { margin: .6rem 0; }
  .surface ul { padding-inline-start: 1.15rem; margin: .4rem 0; }
  .surface ul ul { margin: .2rem 0; }
  .surface li::marker { color: var(--sage); }
  strong { color: var(--forest); }
  a { color: var(--forest); text-decoration: underline; text-underline-offset: .2em; overflow-wrap: anywhere; }
  a:focus-visible, summary:focus-visible { outline: 3px solid var(--sage); outline-offset: 2px; border-radius: 6px; }

  /* Data rows: like the app's daily-worship rows, each with a WaqarStatusBadge */
  .surface .rows { list-style: none; padding: 10px 0; margin: 0; display: grid; gap: 8px; }
  .surface .rows li { background: var(--sage-soft); border-radius: 14px; padding: 10px 14px; margin: 0;
                      display: grid; grid-template-columns: 12px 1fr; column-gap: 12px; align-items: start; }
  .rows .dot { width: 12px; height: 12px; border-radius: 50%; background: var(--forest); margin-top: .62em; }
  .rows b { display: block; color: var(--ink); }
  .rows .purpose { display: block; color: var(--muted); font-size: .97rem; }
  .badge { display: inline-block; margin-top: 6px; background: var(--cream); color: var(--forest); border-radius: 12px;
           padding: 1px 10px; font-size: .82rem; font-weight: 700; line-height: 1.7; }

  .pending { background: var(--pending-bg); color: var(--pending-ink); border-radius: 6px; padding: 0 .35rem; font-weight: 700; }
  footer { margin-top: 32px; padding: 18px 4px 0; border-top: 1px solid var(--line); color: var(--muted); font-size: .92rem;
           display: flex; gap: 10px; align-items: center; }
  footer .icon { width: 28px; height: 28px; border-radius: 7px; overflow: hidden; flex: none; }
  footer .icon svg { display: block; width: 100%; height: 100%; }
  footer p { margin: 0; }
  footer p + p { margin-top: 4px; }
  footer a { font-weight: 700; }
  @media (min-width: 720px) {
    body { font-size: 1.125rem; }
    .banner { min-height: 190px; }
    .banner h1 { font-size: 2.1rem; }
    .toc ol { columns: 2; column-gap: 28px; }
  }
"""

# The approved icon (branding/Waqar_C_Light_APPROVED.svg): same shapes and colours, title/desc dropped (decorative here).
ICON_SVG = ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" aria-hidden="true" focusable="false">'
            '<rect width="1024" height="1024" fill="#F8F6EF"/>'
            '<path d="M218 812 L218 520 Q218 336 512 165 Q806 336 806 520 L806 812" fill="none" stroke="#234F40" '
            'stroke-width="40" stroke-linejoin="round" stroke-linecap="round"/>'
            '<path d="M327 813 L327 558 Q327 433 512 328 Q697 433 697 558 L697 813" fill="none" stroke="#748D7B" '
            'stroke-width="31" stroke-linejoin="round" stroke-linecap="round"/>'
            '<path d="M512 466 L563 518 L512 570 L461 518 Z" fill="#8CA695"/>'
            '<path d="M300 840 Q512 810 723 840" fill="none" stroke="#D7C49E" stroke-width="17" stroke-linecap="round" '
            'opacity=".86"/></svg>')


def skyline_svg() -> str:
    """The app's WaqarSkyline + WaqarHeaderBanner shade as static SVG (same proportions and palette)."""
    w, h = 400.0, 150.0
    shapes = []

    def moon(cx, cy, r):
        # crescent: outer arc down, inner (narrower) arc back up
        return (f'<path d="M{cx:.1f} {cy - r:.1f} A{r:.1f} {r:.1f} 0 1 0 {cx:.1f} {cy + r:.1f} '
                f'A{r * .78:.1f} {r:.1f} 0 1 1 {cx:.1f} {cy - r:.1f} Z"/>')

    def minaret(x, height):            # x = left edge of the 22-wide base; bottom at h
        body = max(height - 35, 8)
        cx = x + 11
        y = h - 8
        out = [f'<rect x="{x:.1f}" y="{y:.1f}" width="22" height="8"/>']
        y -= body
        out.append(f'<rect x="{cx - 6.5:.1f}" y="{y:.1f}" width="13" height="{body:.1f}" rx="2"/>')
        y -= 12
        out.append(f'<rect x="{cx - 1.5:.1f}" y="{y:.1f}" width="3" height="12"/>')
        out.append(moon(cx + 1, y - 5, 4.5))
        return out

    dome_w, dome_h = w * .36, h * .46
    widths = [22, 22, dome_w * 1.1, 22, 22]
    spacing = w * .03
    x = (w - (sum(widths) + spacing * 4)) / 2
    minarets = [h * .63, h * .43, None, h * .69, h * .51]
    for width, height in zip(widths, minarets):
        if height is None:                      # central dome on its base
            base_h, cap_h = dome_h * .27, dome_h * .6
            left = x + (width - dome_w) / 2
            yb = h - base_h
            shapes.append(f'<rect x="{x:.1f}" y="{yb:.1f}" width="{width:.1f}" height="{base_h:.1f}"/>')
            shapes.append(f'<path d="M{left:.1f} {yb:.1f} A{dome_w / 2:.1f} {cap_h:.1f} 0 0 1 {left + dome_w:.1f} {yb:.1f} Z"/>')
            shapes.append(moon(x + width / 2 + 1.5, yb - cap_h - 7, 6))
        else:
            shapes.extend(minaret(x, height))
        x += width + spacing
    return (f'<svg viewBox="0 0 {w:.0f} {h:.0f}" preserveAspectRatio="xMidYMax slice" aria-hidden="true" focusable="false">'
            '<defs>'
            '<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">'
            '<stop offset="0" stop-color="#234F40"/><stop offset=".55" stop-color="#799481"/><stop offset="1" stop-color="#D9C9AA"/>'
            '</linearGradient>'
            '<linearGradient id="shade" x1="0" y1="0" x2="0" y2="1">'
            '<stop offset="0" stop-color="#234F40" stop-opacity=".55"/><stop offset=".5" stop-color="#234F40" stop-opacity="0"/>'
            '</linearGradient>'
            '<radialGradient id="glow"><stop offset="0" stop-color="#fff" stop-opacity=".42"/>'
            '<stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>'
            '</defs>'
            f'<rect width="{w:.0f}" height="{h:.0f}" fill="url(#sky)"/>'
            f'<circle cx="{w * .2:.1f}" cy="{h * .76:.1f}" r="{h * .42:.1f}" fill="url(#glow)"/>'
            f'<g fill="#294936" fill-opacity=".78">{"".join(shapes)}</g>'
            f'<rect y="{h * .92:.1f}" width="{w:.0f}" height="{h * .08:.1f}" fill="#234F40"/>'
            f'<rect width="{w:.0f}" height="{h:.0f}" fill="url(#shade)"/>'
            '</svg>')


def inline(text: str) -> str:
    """Escape, then apply the small Markdown subset used by the policy."""
    out = html.escape(text, quote=False)
    out = re.sub(r"\[\[([^\]]+)\]\]", lambda m: f'<span class="pending">[[{m.group(1)}]]</span>', out)
    out = re.sub(r"\[([^\]]+)\]\((https://[^)\s]+|\./|support\.html)\)",
                 lambda m: f'<a href="{html.escape(m.group(2))}" rel="noopener noreferrer">{m.group(1)}</a>', out)
    # An e-mail address becomes a tappable mailto link, isolated so it keeps its left-to-right order in Arabic text.
    out = re.sub(r"(?<![\w.@/:])([A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,})(?![\w@])",
                 r'<a href="mailto:\1" dir="ltr">\1</a>', out)
    out = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", out)
    return out


def parse(markdown: str, meta_label: str = "تاريخ السريان"):
    body = markdown.split("\n---\n", 1)
    if len(body) != 2:
        raise SystemExit("missing the '---' line that separates the owner note from the page text")
    meta_prefix = f"**{meta_label}:**"
    lines = body[1].strip("\n").splitlines()
    effective = None
    blocks = []          # (kind, payload) in document order
    section = None       # current section: {"title", "items": [...]} items are ('p', text) | ('ul', [(text, [sub])])
    summary = []
    for raw in lines:
        line = raw.rstrip()
        if not line:
            continue
        if line.startswith(meta_prefix):
            effective = line.split(meta_prefix, 1)[1].strip()
            continue
        if line.startswith("## "):
            section = {"title": line[3:].strip(), "items": []}
            blocks.append(section)
            continue
        target = section["items"] if section else summary
        if line.startswith("  - "):
            if not target or target[-1][0] != "ul" or not target[-1][1]:
                raise SystemExit(f"nested bullet without a parent: {line}")
            target[-1][1][-1][1].append(line[4:].strip())
        elif line.startswith("- "):
            if not target or target[-1][0] != "ul":
                target.append(("ul", []))
            target[-1][1].append((line[2:].strip(), []))
        else:
            target.append(("p", line.strip()))
    if effective is None:
        raise SystemExit(f"missing the '{meta_prefix}' line")
    return effective, summary, blocks


def render_items(items, rows=False) -> str:
    parts = []
    for kind, payload in items:
        if kind == "p":
            parts.append(f"<p>{inline(payload)}</p>")
            continue
        if rows:
            lis = []
            for text, _ in payload:
                m = re.fullmatch(r"\*\*(.+?)\*\*:\s*(.+?)\s*_\((.+)\)_", text)
                if not m:
                    raise SystemExit(f"section 2 bullet is not '**name**: purpose _(storage)_': {text}")
                lis.append(f'  <li><span class="dot" aria-hidden="true"></span><div><b>{inline(m.group(1))}</b>'
                           f'<span class="purpose">{inline(m.group(2))}</span>'
                           f'<span class="badge">{inline(m.group(3))}</span></div></li>')
            parts.append('<ul class="rows">\n' + "\n".join(lis) + "\n</ul>")
            continue
        lis = []
        for text, subs in payload:
            sub = ""
            if subs:
                sub = "\n    <ul>\n" + "\n".join(f"      <li>{inline(s)}</li>" for s in subs) + "\n    </ul>\n  "
            lis.append(f"  <li>{inline(text)}{sub}</li>")
        parts.append("<ul>\n" + "\n".join(lis) + "\n</ul>")
    return "\n".join(parts)


def build(markdown: str, page: dict = PAGES[0]) -> str:
    effective, summary, sections = parse(markdown, page["meta"])
    toc = "\n".join(f'    <li><a href="#s{i}">{inline(re.sub(r"^[٠-٩]+\.\s*", "", s["title"]))}</a></li>'
                    for i, s in enumerate(sections, start=1))
    other_href, other_label = page["other"]
    blocks = []
    for index, section in enumerate(sections, start=1):
        rows = bool(page["rows_section"]) and section["title"].startswith(page["rows_section"])
        blocks.append(f'<section class="block" aria-labelledby="s{index}">\n<h2 id="s{index}">{inline(section["title"])}</h2>\n'
                      f'<div class="surface">\n{render_items(section["items"], rows)}\n</div>\n</section>')
    return f"""<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'">
<meta name="referrer" content="no-referrer">
<meta name="color-scheme" content="light">
<meta name="theme-color" content="#F8F6EF">
<meta name="description" content="{page["description"]}">
<title>{page["title"]} — وقار</title>
<!-- Generated by docs/app-store/privacy/tools/build_privacy_page.py from {page["source"].name}. Do not edit by hand. -->
<style>{CSS}</style>
</head>
<body>
<div class="wrap">
<header>
  <div class="brand">
    <div class="icon">{ICON_SVG}</div>
    <div><p class="name">وقار</p><p class="kind">تطبيق إسلامي لأجهزة iPhone</p></div>
  </div>
  <div class="banner">
    {skyline_svg()}
    <div class="text">
      <h1>{page["title"]}</h1>
      <p>{page["meta"]}: {inline(effective)}</p>
    </div>
  </div>
</header>

<main>
<section class="summary" aria-label="الخلاصة">
{render_items(summary)}
</section>

<details class="toc">
  <summary>{page["toc"]}</summary>
  <ol>
{toc}
  </ol>
</details>

{chr(10).join(blocks)}
</main>

<footer>
  <div class="icon">{ICON_SVG}</div>
  <div>
    <p><a href="{other_href}">{other_label}</a></p>
    <p>وقار — {page["title"]}. لا تستخدم هذه الصفحة ملفات تعريف الارتباط ولا أدوات تحليل ولا نصوصًا برمجية.</p>
  </div>
</footer>
</div>
</body>
</html>
"""


def validate(page: str, require_final: bool) -> list:
    problems = []
    if not re.search(r'<html lang="ar" dir="rtl">', page):
        problems.append("page is not lang=ar dir=rtl")
    if re.search(r"<script|<iframe|<img|<link\b|<object|<embed|@import|url\((?!#)|\son[a-z]+=", page, re.I):
        problems.append("page loads or embeds something external, or has an event handler")
    if "Content-Security-Policy" not in page or "default-src 'none'" not in page:
        problems.append("strict Content-Security-Policy missing")
    for href in re.findall(r'href="([^"]+)"', page):
        if not href.startswith(ALLOWED_LINK_PREFIXES):
            problems.append(f"unexpected link: {href}")
    left = re.findall(r"\[\[[^\]]+\]\]", page)
    if require_final and left:
        problems.append(f"{len(left)} owner placeholder(s) still present: {sorted(set(left))}")
    return problems


def fill(markdown: str, values: dict) -> str:
    email = values.get("email")
    if email is not None and not re.fullmatch(r"[^@\s<>\"']+@[^@\s<>\"']+\.[^@\s<>\"']+", email):
        raise SystemExit(f"not a valid e-mail address: {email!r}")
    for key, value in values.items():
        if PLACEHOLDERS[key] not in markdown:
            raise SystemExit(f"{key} is already filled in PRIVACY_POLICY_AR.md; edit the Markdown by hand to change it")
        if not value.strip() or "[[" in value or "]]" in value or "<" in value or ">" in value:
            raise SystemExit(f"invalid value for {key}: {value!r}")
        markdown = markdown.replace(PLACEHOLDERS[key], value.strip())
    return markdown


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--developer-name")
    parser.add_argument("--email")
    parser.add_argument("--effective-date")
    parser.add_argument("--require-final", action="store_true")
    args = parser.parse_args()
    markdown = SOURCE.read_text(encoding="utf-8")
    given = {"developer_name": args.developer_name, "email": args.email, "effective_date": args.effective_date}
    given = {k: v for k, v in given.items() if v is not None}
    if given:
        markdown = fill(markdown, given)
        SOURCE.write_text(markdown, encoding="utf-8", newline="\n")
        print("filled owner values into PRIVACY_POLICY_AR.md: " + ", ".join(sorted(given)))
    problems, remaining = [], 0
    for spec in PAGES:
        text = markdown if spec["source"] == SOURCE else spec["source"].read_text(encoding="utf-8")
        page = build(text, spec)
        problems += [f"{spec['outputs'][0].name}: {p}" for p in validate(page, args.require_final)]
        for out in spec["outputs"]:
            out.parent.mkdir(parents=True, exist_ok=True)
            out.write_text(page, encoding="utf-8", newline="\n")
            print(f"wrote {out.relative_to(PRIVACY.parents[2])}")
        remaining += len(re.findall(r"\[\[[^\]]+\]\]", page))
    print(f"owner placeholders remaining: {remaining}")
    if problems:
        for p in problems:
            print("FAIL", p)
        return 1
    print("RESULT: valid" + (" and final (ready to publish)" if remaining == 0 else " (not final: placeholders remain)"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
