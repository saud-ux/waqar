#!/usr/bin/env python3
"""Writes the <code>.lproj strings that iOS shows by itself (permissions, Shortcuts, Control Center) for every language of
the app but Arabic and English (D215, D282). The words are those of App/Resources/Languages/waqar_words_<code>.json, by the
Arabic that ar.lproj and the App Intents use; a word that is missing there stays in English.

  python3 build_language_strings.py           write the folders
  python3 build_language_strings.py --check   exit 1 when a folder is not as the word files say
"""
import json, plistlib, re, sys
from pathlib import Path

STARTER = Path(__file__).resolve().parents[1] / 'WaqarXcodeStarter'
LINE = re.compile(r'^"((?:[^"\\]|\\.)*)" = "((?:[^"\\]|\\.)*)";$', re.M)
HEAD = '/* D282: made by tools/build_language_strings.py from waqar_words_%s.json. Do not edit. */\n'


def read(path):
    return dict(LINE.findall(path.read_text(encoding='utf-8')))


def files():
    with open(STARTER / 'App/Info.plist', 'rb') as f:
        codes = [c for c in plistlib.load(f)['CFBundleLocalizations'] if c not in ('ar', 'en')]
    for code in codes:
        words = json.loads((STARTER / f'App/Resources/Languages/waqar_words_{code}.json').read_text(encoding='utf-8'))
        for target in ('App', 'Widgets'):
            arabic, english = read(STARTER / target / 'ar.lproj/InfoPlist.strings'), read(STARTER / target / 'en.lproj/InfoPlist.strings')
            # InfoPlist's keys are Apple's; the app's name is the Latin one, as in English.
            info = {k: v if k == 'CFBundleDisplayName' and target == 'App' else words.get(arabic[k], v) for k, v in english.items()}
            local = {k: words.get(k, v) for k, v in read(STARTER / target / 'en.lproj/Localizable.strings').items()}
            for name, table in (('InfoPlist', info), ('Localizable', local)):
                lines = ''.join('"%s" = "%s";\n' % (k, v.replace('\\', '\\\\').replace('"', '\\"') if v not in english.values() else v)
                                for k, v in table.items())
                yield STARTER / target / f'{code}.lproj/{name}.strings', HEAD % code + lines


stale = []
for path, text in files():
    if '--check' in sys.argv:
        if not path.exists() or path.read_text(encoding='utf-8') != text:
            stale.append(str(path))
    else:
        path.parent.mkdir(exist_ok=True)
        path.write_text(text, encoding='utf-8')
if stale:
    print('not as the word files say:', *stale, sep='\n  ')
    sys.exit(1)
