#!/usr/bin/env python3
"""Build the «مصحف المدينة» 1421H page data the reader draws with the KFGQPC QPC V2 page fonts (D261).

Inputs (stored unchanged, checksummed in MANIFEST.json beside them), from the Quranic Universal Library
(qul.tarteel.ai), King Fahd Glorious Quran Printing Complex material, free for personal and commercial use:
  progressive/phase-05/data/qul-qpc-v2/qpc-v2-15-lines.db.zip   — «KFGQPC V2 layout (1421H print)»: 604 pages × 15 lines
  progressive/phase-05/data/qul-qpc-v2/qpc-v2.json.zip          — «QPC V2 Glyph – word by word»: one glyph per word
Output: progressive/phase-08/WaqarXcodeStarter/App/Resources/Quran/waqar_madinah_1421.sqlite with
  line(page, line, kind, centered, surah, glyphs, first_word, last_word)   kind: ayah | surah_name | basmallah
  word(id, surah, ayah, word, page, line, glyph)                           glyph text is the page font's code for the word
The fonts (p1.ttf … p604.ttf) are NOT in the repository; the app downloads each page's font on demand.
Run: python3 progressive/phase-05/tools/build_madinah_1421.py [--check]
"""
import hashlib, io, json, os, sqlite3, sys, tempfile, zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
DATA = os.path.join(ROOT, 'progressive/phase-05/data/qul-qpc-v2')
OUT = os.path.join(ROOT, 'progressive/phase-08/WaqarXcodeStarter/App/Resources/Quran/waqar_madinah_1421.sqlite')
INPUTS = {'qpc-v2-15-lines.db.zip': 99483, 'qpc-v2.json.zip': 1133859}


def sha(path):
    return hashlib.sha256(open(path, 'rb').read()).hexdigest()


def main():
    manifest = json.load(open(os.path.join(DATA, 'MANIFEST.json')))
    for name, size in INPUTS.items():
        p = os.path.join(DATA, name)
        assert os.path.getsize(p) == size, f'{name}: size changed'
        assert sha(p) == manifest['files'][name]['sha256'], f'{name}: checksum changed'
    with zipfile.ZipFile(os.path.join(DATA, 'qpc-v2.json.zip')) as z:
        words = json.loads(z.read('qpc-v2.json'))
    with zipfile.ZipFile(os.path.join(DATA, 'qpc-v2-15-lines.db.zip')) as z, tempfile.TemporaryDirectory() as tmp:
        db = os.path.join(tmp, 'layout.db'); open(db, 'wb').write(z.read('qpc-v2-15-lines.db'))
        src = sqlite3.connect(db)
        info = src.execute('select name, number_of_pages, lines_per_page from info').fetchone()
        assert info[1:] == (604, 15), info
        rows = src.execute('select page_number, line_number, line_type, is_centered, first_word_id, last_word_id, surah_number '
                           'from pages order by page_number, line_number').fetchall()
    by_id = {w['id']: w for w in words.values()}
    assert len(by_id) == 83668, len(by_id)
    lines, placed = [], {}
    for page, line, kind, centered, a, b, surah in rows:
        if kind == 'ayah':
            ids = range(int(a), int(b) + 1)
            glyphs = ''.join(by_id[i]['text'] for i in ids)
            for i in ids:
                assert i not in placed, f'word {i} placed twice'
                placed[i] = (page, line)
            lines.append((page, line, kind, int(centered or 0), None, glyphs, int(a), int(b)))
        else:
            lines.append((page, line, kind, int(centered or 0), int(surah) if surah not in ('', None) else None, '', None, None))
    assert len(placed) == len(by_id), 'some words are on no line'
    assert {p for p, *_ in lines} == set(range(1, 605))
    out = OUT + '.tmp' if '--check' in sys.argv else OUT
    if os.path.exists(out): os.remove(out)
    c = sqlite3.connect(out)
    c.executescript('''
      CREATE TABLE line(page INTEGER NOT NULL, line INTEGER NOT NULL, kind TEXT NOT NULL, centered INTEGER NOT NULL,
                        surah INTEGER, glyphs TEXT NOT NULL, first_word INTEGER, last_word INTEGER, PRIMARY KEY(page, line));
      CREATE TABLE word(id INTEGER PRIMARY KEY, surah INTEGER NOT NULL, ayah INTEGER NOT NULL, word INTEGER NOT NULL,
                        page INTEGER NOT NULL, line INTEGER NOT NULL, glyph TEXT NOT NULL);
      CREATE INDEX word_verse ON word(surah, ayah);
      CREATE TABLE provenance(key TEXT PRIMARY KEY, value TEXT NOT NULL);''')
    c.executemany('INSERT INTO line VALUES (?,?,?,?,?,?,?,?)', lines)
    c.executemany('INSERT INTO word VALUES (?,?,?,?,?,?,?)',
                  [(i, int(w['surah']), int(w['ayah']), int(w['word']), *placed[i], w['text']) for i, w in sorted(by_id.items())])
    c.executemany('INSERT INTO provenance VALUES (?,?)', [
        ('edition', info[0]), ('publisher', 'King Fahd Glorious Quran Printing Complex'),
        ('source', 'Quranic Universal Library, qul.tarteel.ai: kfgqpc-v2-layout-1421h-print, qpc-v2-glyph-word-by-word, qpc-v2-font'),
        ('terms', 'Free for personal and commercial use; all rights remain with the Complex (dm.qurancomplex.gov.sa/en/copyright-2)'),
        ('attribution', 'QPC V2 Font by King Fahd Glorious Quran Printing Complex'),
        ('decision', 'D261')])
    c.commit(); c.execute('VACUUM'); c.close()
    if '--check' in sys.argv:
        same = open(out, 'rb').read() == open(OUT, 'rb').read(); os.remove(out)
        print('PASS' if same else 'FAIL: generated file differs'); sys.exit(0 if same else 1)
    print(f'wrote {os.path.relpath(OUT, ROOT)}: {len(lines)} lines, {len(by_id)} words')


if __name__ == '__main__':
    main()
