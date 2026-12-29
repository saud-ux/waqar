#!/usr/bin/env python3
"""The tajweed colours of the reader (D273), from the King Fahd Complex's «QPC Hafs Tajweed» text (QUL, ayah words with
<rule class=…> around the letters). No colour is chosen here: a rule is the source's own, laid over the app's own mushaf
text letter by letter, and the app's text is never changed. What cannot be laid exactly stops the build.

    python3 progressive/phase-08/tools/build_tajweed.py docs/tajweed-source/qpc-hafs-tajweed.json.gz      (needs uharfbuzz)

Writes App/Resources/Quran/waqar_tajweed.txt, a line for each coloured ayah: `surah:ayah word:letters:glyphs …`, where word is
the word's place among the reader's parts of the verse, letters one code for each UTF-16 unit of the part and glyphs one
for each glyph of the font, from left to right («.» is the page's ink). A trailing «!» is a word with the Name of Allah
coloured in part: the font has it as one glyph, so it is shaped with its ligatures off.
"""
import collections, difflib, gzip, hashlib, json, pathlib, re, sqlite3, sys, unicodedata
import uharfbuzz as hb

SHA = 'cd0b16e25cd69dbfddad11c5d2fb509c1f252bb6ccb249cf74f224a6d10908b7'
QURAN = pathlib.Path(__file__).resolve().parents[1] / 'WaqarXcodeStarter/App/Resources/Quran'
# The source's rules, as on the review page (/tajweed/). The natural madd has no colour there.
CODES = {
    'madda_necessary': 'L', 'madda_obligatory_mottasel': 'W', 'madda_obligatory_monfasel': 'W', 'madda_permissible': 'J',
    'ghunnah': 'n', 'ikhafa': 'k', 'idgham_ghunnah': 'd', 'iqlab': 'b', 'ikhafa_shafawi': 'm', 'idgham_shafawi': 'S', 'qalaqah': 'q',
    'idgham_wo_ghunnah': 'x', 'ham_wasl': 'g', 'laam_shamsiyah': 'g', 'slnt': 'g', 'idgham_mutajanisayn': 'g', 'idgham_mutaqaribayn': 'g',
    'madda_normal': '.',
}
TOKEN = re.compile(r"<rule class=['\"]?([a-z_]+)['\"]?(?: [^<>]*)?>|(</rule>)|(.)", re.S)
RUB = '\u06de '
VOWELS = '\u064b\u064c\u064d\u064e\u064f\u0650\u0651\u06e2'
OFF = {'liga': False, 'clig': False, 'calt': False}
# The same letter or mark written with another code point in the two texts (a tanwin, a sukun, an undotted ya); the carrier of a
# small alef and a joiner have nothing of their own.
SAME = str.maketrans({'\u0649': '\u064a', '\u066e': '\u064a', '\u0640': None, '\u200c': None, '\u200d': None, '\u08f0': '\u064b', '\u08f1': '\u064c', '\u08f2': '\u064d', '\u0652': '\u06e1',
                      '\u06eb': '\u06ec', '\u065c': '\u06ea'})

face = hb.Face(hb.Blob.from_file_path(str(QURAN / 'kfgqpc_hafs_v30.ttf')))
font = hb.Font(face)


def glyphs(text, features=None):
    """(glyph, the letter it is drawn for), from left to right."""
    buffer = hb.Buffer()
    buffer.cluster_level = hb.BufferClusterLevel.CHARACTERS
    buffer.add_str(text)
    buffer.direction, buffer.script, buffer.language = 'rtl', 'Arab', 'ar'
    hb.shape(font, buffer, features or {})
    return [(info.codepoint, info.cluster) for info in buffer.glyph_infos]


def parts(verse):
    """The reader's own cut (WaqarMushaf.parts / MushafSheet.parts), without the end mark."""
    cut = verse.split(' ')
    if len(cut) > 1 and cut[0] + ' ' == RUB:
        cut = [RUB + cut[1]] + cut[2:]
    return cut[:-1]


def read(marked):
    """The word and a code for each of its letters. A few rules lie inside another: the inner one is the letter's own."""
    text, codes, open_rules = '', '', []
    for m in TOKEN.finditer(marked):
        if m[1]:
            open_rules.append(CODES[m[1]])
        elif m[2]:
            open_rules.pop()
        elif m[3] in '<>':
            raise SystemExit(f'not understood: {marked!r}')
        else:
            text += m[3]
            codes += open_rules[-1] if open_rules else '.'
    if open_rules:
        raise SystemExit(f'not closed: {marked!r}')
    return text, codes


def lay(source, codes, target, where):
    """The codes on the app's letters: equal letters face each other, and a coloured one may never be left out."""
    if source == target:
        return codes
    def plain(text):
        kept = [(c, i) for c, i in ((c.translate(SAME), i) for i, c in enumerate(text)) if c]
        # The marks of a letter in one order, and those written after a bare alef before it (كُلّٗا), however each text has them.
        out = []
        for c, i in kept:
            at = len(out)
            if c in VOWELS:
                while at and unicodedata.combining(out[at - 1][0]):
                    at -= 1
                at = at - 1 if at and out[at - 1][0] == '\u0627' else len(out)
            while unicodedata.combining(c) and at and unicodedata.combining(out[at - 1][0]) and out[at - 1][0] > c:
                at -= 1
            out.insert(at, (c, i))
        return out
    a, b = plain(source), plain(target)
    out = ['.'] * len(target)
    for tag, a0, a1, b0, b1 in difflib.SequenceMatcher(None, [c for c, _ in a], [c for c, _ in b], autojunk=False).get_opcodes():
        if tag == 'equal':
            for (_, i), (_, j) in zip(a[a0:a1], b[b0:b1]):
                out[j] = codes[i]
        else:
            # A pause sign is not read, so the colour some have in the source means nothing.
            left = [(c, codes[i]) for c, i in a[a0:a1] if codes[i] != '.' and not '\u06d6' <= c <= '\u06dc']
            # ءَا۬عۡجَمِيّٞ: the source has the dot of the eased hamza after the tanwin, inside its colour; its place is the alef.
            if where == '41:44' and left == [('\u06ec', 'd')]:
                left = []
            if left:
                PROBLEMS.append(f'{where}: {left} of {ascii(source)} has no place in {ascii(target)}')
            CHANGES[(''.join(c for c, _ in a[a0:a1]), ''.join(c for c, _ in b[b0:b1]))] += 1
    # The carrier of a small alef takes the alef's colour.
    for i, c in enumerate(target[:-1]):
        if c == '\u0640' and target[i + 1] == '\u0670':
            out[i] = out[i + 1]
    return ''.join(out)


PROBLEMS, CHANGES = [], collections.Counter()


def main(path, partial=False):
    raw = pathlib.Path(path).read_bytes()
    if path.endswith('.gz'):
        raw = gzip.decompress(raw)
    if not partial and hashlib.sha256(raw).hexdigest() != SHA:
        raise SystemExit('not the reviewed source file')
    source = collections.defaultdict(list)
    for key, value in json.loads(raw).items():
        surah, ayah, word = map(int, key.split(':'))
        text = value['text'] if isinstance(value, dict) else value
        if not re.fullmatch('[٠-٩]+', re.sub('<[^>]*>', '', text).strip()):
            source[surah, ayah].append((word, text))
    db = sqlite3.connect(QURAN / 'waqar_hafs.sqlite')
    lines, count, off = [], collections.Counter(), 0
    for surah, ayah, uthmani in db.execute('select sura, aya, uthmani from verse order by sura, aya'):
        where, words = f'{surah}:{ayah}', [read(t) for _, t in sorted(source.get((surah, ayah), []))]
        if not words:
            if not partial:
                raise SystemExit(f'{where} is not in the source')
            continue
        target = parts(uthmani)
        # The verse as one string, so that a word cut in two places in one text does not matter.
        text, codes = ' '.join(w for w, _ in words), '.'.join(c for _, c in words)
        if text.startswith(RUB):
            text, codes = text[2:], codes[2:]
        whole = ' '.join(target)
        head = 2 if whole.startswith(RUB) else 0
        laid = '.' * head + lay(text, codes, whole[head:], where)
        line, at = [], 0
        for index, part in enumerate(target):
            # «۞ » is inside the first part.
            # A pause sign is not read: it stays in ink, though the source has some of them inside a rule.
            letters = ''.join('.' if '\u06d6' <= c <= '\u06dc' else code for c, code in zip(part, laid[at:at + len(part)]))
            at += len(part) + 1
            if set(letters) <= {'.'}:
                continue
            assert len(part) == len(part.encode('utf-16-le')) // 2
            shaped, mark = glyphs(part), ''
            def split(run):
                ends = sorted({c for _, c in run}) + [len(part)]
                return [part[a:b] for a, b in zip(ends, ends[1:]) if len(set(letters[a:b])) > 1]
            if split(shaped):
                shaped, mark = glyphs(part, OFF), '!'
                off += 1
                if split(shaped):
                    PROBLEMS.append(f'{where}: one glyph for two colours in {part} {split(shaped)}')
            count.update(letters.replace('.', ''))
            line.append(f'{index}:{letters}:{"".join(letters[c] for _, c in shaped)}{mark}')
        if line:
            lines.append(' '.join([where, *line]))
    print('coloured letters', dict(count), 'in', len(lines), 'ayat; ligatures off in', off, 'words')
    print('written differently in the two texts:', [(ascii(a), ascii(b), n) for (a, b), n in CHANGES.most_common(30)])
    if PROBLEMS:
        print('\n'.join(PROBLEMS[:60]), f'\n{len(PROBLEMS)} problems')
        if not partial:
            raise SystemExit(1)
    (QURAN / 'waqar_tajweed.txt').write_text('\n'.join(lines) + '\n', encoding='ascii')


if __name__ == '__main__':
    main(sys.argv[1], partial='--partial' in sys.argv)
