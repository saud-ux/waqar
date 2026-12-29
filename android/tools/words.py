#!/usr/bin/env python3
"""D281: puts the translated words in the app. Run it from `android/`.

  python3 tools/words.py <folder of <code>.json>   copies each language's words into assets/lang (only the app's own keys,
                                                    in English's order, plus the «…|few» plurals) and lists what is missing
  python3 tools/words.py                           only the second half: writes res/values-<code>/*.xml, the names that
                                                    the phone itself shows (widgets, tile, app), from assets/lang
"""
import json, os, re, sys
from xml.sax.saxutils import escape, unescape

LANGS = "ur id tr fr bn hi fa ru es de".split()
RES, LANG = "app/src/main/res", "app/src/main/assets/lang"
FILES = ["strings", "widget_strings", "lock_strings", "listening"]
ENTRY = re.compile(r'<string name="(\w+)"([^>]*)>(.*?)</string>', re.S)
SLOT = re.compile(r"\{\d*\}")


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)


def copy(folder):
    english = load(f"{LANG}/en.json")
    for code in LANGS:
        source = f"{folder}/{code}.json"
        if not os.path.exists(source):
            print(code, "has no file")
            continue
        words = load(source)
        kept = {k: words[k] for k in english if words.get(k, "").strip()}
        kept.update({k: v for k, v in words.items() if k.endswith("|few")})
        for k, v in list(kept.items()):
            if len(SLOT.findall(k)) != len(SLOT.findall(v)):
                print(code, "another number of {}, left out:", k, "=>", v)
                del kept[k]
        write(f"{LANG}/{code}.json", json.dumps(kept, ensure_ascii=False, indent=0) + "\n")
        missing = [k for k in english if k not in kept]
        print(code, len(kept), "words, missing", len(missing), missing[:5])


def resources():
    def entries(folder, name):
        path = f"{RES}/{folder}/{name}.xml"
        return ENTRY.findall(open(path, encoding="utf-8").read()) if os.path.exists(path) else []
    for code in LANGS:
        if not os.path.exists(f"{LANG}/{code}.json"):
            continue
        words = load(f"{LANG}/{code}.json")
        # Android's folder for Indonesian keeps the old code.
        folder = "values-" + {"id": "in"}.get(code, code)
        for name in FILES:
            english = {n: v for n, _, v in entries("values-en", name)}
            rows = []
            for key, more, arabic in entries("values", name):
                if 'translatable="false"' in more or key not in english:
                    continue
                plain = unescape(arabic).replace("\\'", "'")
                word = words.get(plain)
                if word is None:
                    print(code, name, key, "is not translated; English stands there")
                    text = english[key]
                else:
                    text = escape(word).replace("\\", "\\\\").replace("'", "\\'").replace('"', '\\"')
                rows.append(f'    <string name="{key}">{text}</string>')
            if rows:
                write(f"{RES}/{folder}/{name}.xml", '<?xml version="1.0" encoding="utf-8"?>\n<!-- Written by tools/words.py from assets/lang. -->\n<resources>\n' + "\n".join(rows) + "\n</resources>\n")


if len(sys.argv) > 1:
    copy(sys.argv[1])
resources()
