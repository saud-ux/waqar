#!/usr/bin/env python3
"""Rebuilds waqar_names_v2.json, names/<lang>-<version>.json.gz, index-names.json, evidence_source.json, checks.json, REVIEW_AR.md.

Run: python3 build_names.py          (uses work/cache; delete that folder for a fresh download)
Religious text is only copied: TerminologyEnc.com (name, meaning), QuranEnc.com's file of At-Tafsir Al-Muyassar, HadeethEnc.com, IslamEnc.com.
The tables below hold decisions about places and links only, never religious text."""
import unicodedata, sys, os, re, json, html, gzip, hashlib, sqlite3, collections, datetime, itertools
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from fetch import get, many, HERE, path
RES = os.environ.get('WAQAR_RES', '/home/user/waqar/progressive/phase-08/WaqarXcodeStarter/App/Resources/')
DAY = datetime.date.fromtimestamp(os.path.getmtime(path('https://terminologyenc.com/ar/browse/category/758'))).isoformat() \
    if os.path.exists(path('https://terminologyenc.com/ar/browse/category/758')) else datetime.date.today().isoformat()
TE = 'https://terminologyenc.com'; IE = 'https://islamenc.com'; HE = 'https://hadeethenc.com'
TAFSIR = 'https://quranenc.com/api/v1/translation/sura/arabic_moyassar/{}'

# A verse whose word is another form of the name (plural, with a pronoun, another case): (name, word as in the mushaf's plain text).
FORMS = {'الوارث': 'الوارثون الوارثين', 'الخالق': 'الخالقين الخالقون', 'المقتدر': 'مقتدرون', 'المولى': 'مولانا مولاكم', 'الحسيب': 'حاسبين', 'الرب': 'ربه', 'المتعالي': 'المتعال',}
# The source counts it by another reading; in the app's mushaf (Hafs) the word describes the Throne.
NOT_IN_HAFS = {('الكريم', 23, 116)}
# HadeethEnc's hadith of each name with no verse, found by searching the text of all its Arabic hadiths; the regex must be in the text.
HADITH = {'السبوح': (6015, 'سبوح قدوس'), 'المقدم': (5483, 'أنت المقدم'), 'المؤخر': (5483, 'وأنت المؤخر'), 'الرفيق': (5797, 'الله رفيق'),
          'المحسن': (6326, 'الله محسن'), 'القابض': (8290, 'المسعر القابض'), 'الباسط': (8290, 'القابض الباسط'), 'الرب': (3588, 'مرضاة للرب'), 'الشافي': (5542, 'أنت الشافي'), 'السيد': (3389, 'السيد الله'),
          'الوتر': (10416, 'وهو وتر'), 'الحيي': (5499, 'ربكم حيي'), 'الطيب': (4316, 'الله طيب'), 'الجميل': (6209, 'الله جميل')}
# No verse, and HadeethEnc has no hadith with the name: the hadith their own page for the name gives, cut out of it as it stands (start of the quote).
PAGE_HADITH = {'المنان': '(اللهم أسألك', 'الجواد': '(... إن الله جواد', 'المعطي': '(مَنْ يُرِدِ', 'الحكم': '(إنَّ اللهَ هو الحَكَم'}
# The list: Ibn Uthaymin, al-Qawa'id al-Muthla, pp. 15-16. BOOK holds the two saved pages; the app's list must equal theirs.
BOOK = [f'{HERE}/book/s19.html', f'{HERE}/book/s20.html']
LIST = {'title': 'القواعد المثلى في صفات الله وأسمائه الحسنى', 'author': 'محمد بن صالح العثيمين', 'publisher': 'الجامعة الإسلامية، المدينة المنورة', 'edition': 'الطبعة الثالثة، 1421هـ',
        'pages': '15-16', 'url': 'https://shamela.ws/book/8874/19', 'urls': ['https://shamela.ws/book/8874/19', 'https://shamela.ws/book/8874/20']}
OTHER_PAGE = {'المتعالي': 'المتعال'}     # that page itself says the two are one name; checked below
SHARED = {'الخلاق': '1549', 'المليك': '1552', 'الغفار': '1565', 'الحافظ': '1578', 'القهار': '1616', 'القابض': '1634', 'الباسط': '1634'}
# Languages whose title of the shared card does not plainly give this second name (read one by one): left out.
ONE_NAME = {'الخلاق': 'lt ne sq sw', 'المليك': 'lt mos sq sw th am', 'الغفار': 'bs lt sq sw', 'الحافظ': 'bs lt mos pt ro sq sw th', 'القهار': 'bs lt mos pt sw'}
RTL = {'ar', 'ur', 'fa', 'prs', 'ps', 'ku', 'kmr', 'ug', 'dv', 'nqo'}

strip = lambda x: re.sub('[\u0610-\u061a\u064b-\u065f\u0670\u06d6-\u06ed\u0640]', '', unicodedata.normalize('NFC', x))
def norm(x):
    x = re.sub('[أإآٱ]', 'ا', strip(x)).replace('ءو', 'وو')
    return x.translate({ord(a): b for a, b in {'ى': 'ي', 'ئ': 'ي', 'ؤ': 'و', 'ة': 'ه', 'ء': None}.items()})
letters = lambda x: re.sub('[^ا-ي]', '', norm(x))
skeleton = lambda x: re.sub('[اوي]', '', letters(x))          # forgives spelling of long vowels only
text = lambda x: html.unescape(re.sub(r'<[^>]+>', '', re.sub(r'\s*<br\s*/?>\s*', '\n', x))).strip()

def mushaf():
    db = sqlite3.connect(f'file:{RES}Quran/waqar_hafs.sqlite?mode=ro', uri=True)
    V, S, N = {}, {}, {}
    for s, a, n, plain, uth in db.execute('select sura,aya,sura_name_ar,imlaei,uthmani from verse'):
        V[s, a] = (plain, uth); S[letters(n)] = s; N[s] = strip(n)
    assert len(V) == 6236
    return V, S, N
V, SURA, SURANAME = mushaf()
SK = {k: skeleton(v[0]) for k, v in V.items()}

REF = re.compile(r'[\[(]\s*([ء-ي\u0640\u064b-\u0652 ]+?)\s*(?::|(?=آية))\s*(?:من\s+)?(?:ال)?(?:[آا]ية)?\s*([\d،,\- ]*)\s*[\])]')
def references(evidence, cutsunnah=True):
    """The verses the page quotes for the name, before its part about the Sunnah: (as written, [(surah, ayah)], quote, corrected)."""
    cut = re.search('[أا]م[َّ]*ا في الس', re.sub('[\u064b-\u0650\u0652]', lambda m: '\0', evidence).replace('\0', ''))
    if cut and cutsunnah:  # place of the cut in the text with its marks
        n = 0
        for i, ch in enumerate(evidence):
            if n == cut.start(): evidence = evidence[:i]; break
            n += not ('\u064b' <= ch <= '\u0650' or ch == '\u0652')
    out, last = [], 0
    for m in REF.finditer(evidence):
        surah = SURA.get(letters(m[1]))
        if not surah: continue
        before = evidence[last:m.start()]; last = m.end()
        q = re.findall(r'[{(]((?:[^{}()]|\(\d+\))*)[})]\s*$', before)
        quote = q[0] if q else re.split(r'[{(]', before)[-1]
        n = [int(x) for x in re.findall(r'\d+', m[2])]
        if '-' in m[2] and len(n) == 2: n = list(range(n[0], n[1] + 1))
        out.append((m[0], [(surah, a) for a in n], quote))
    if not out and evidence.startswith('قال تعالى'):   # one page gives the verse with no surah and no number
        for q in re.findall(r'[{(]([^{}()]{12,})[})]', evidence): out.append(('(بلا رقم آية)', [], q))
    done = []
    for raw, places, quote in out:
        w = skeleton(quote)
        if places and all(p in SK for p in places) and w in ''.join(SK[p] for p in places): done.append((raw, places, quote, False)); continue
        found = [k for k, v in SK.items() if w in v]
        done.append((raw, found if len(found) == 1 else [], quote, True))
    return done

def word_of(name, place):
    """'exact': the name itself (with or without ال, a joined و ف ب ل ك, or tanwin's alif); 'form': a form in FORMS; '' : neither."""
    words = [letters(w) for w in V[place][0].split()]
    if ' ' in name:
        joined, w = ' '.join(words), ' '.join(letters(x) for x in name.split())
        if w in joined: return 'exact', name
        if name.startswith('ذو ') and 'ذي' + w[2:] in joined: return 'form', 'ذي' + name[2:]
        return '', ''
    base = letters(name); bare = base[2:] if base.startswith('ال') and name != 'الله' else base
    for raw, w in zip(V[place][0].split(), words):
        for x in {w, w[:-1] if w.endswith('ا') else w}:
            if re.fullmatch(rf'[وف]?[بلك]?(?:ا?ل)?{bare}', x) or (name == 'الله' and re.fullmatch('[وف]?(?:[ب]?الله|لله)', x)): return 'exact', raw
    for raw, w in zip(V[place][0].split(), words):
        if w in [letters(f) for f in FORMS.get(name, '').split()]: return 'form', raw
    return '', ''

def term_page(i):
    t = get(f'{TE}/ar/browse/term/{i}')
    box = lambda k: text(re.search(rf'id="{k}">(.*?)</span>', t, re.S)[1])
    r = {'id': i, 'plain': html.unescape(re.search(r'<title>(.*?)</title>', t, re.S)[1]).split(' - ')[0].strip(), 'full': box('t_title'),
         'meaning': box('t_brief_expl'), 'evidence': box('t_ling_def'), 'tr': collections.defaultdict(dict), 'native': {}}
    for lang, native, body, field in re.findall(r'lang="([a-z]+)">\s*<div class="alert[^>]*>\s*<span[^>]*><b>(.*?)</b></span>(.*?)<button[^>]*data-det="\d+/(title|brief_expl)/', t, re.S):
        r['tr'][lang][field] = text(body); r['native'][lang] = native
    return r

CARD = {}
def card(lang, c):
    """(title, short meaning whole, evidence) of a card, or None."""
    if (lang, c) in CARD: return CARD[lang, c]
    url = f'{IE}/{lang}/enc/104/card/{c}'
    if not os.path.exists(path(url)) and lang != 'ar': return None
    t = get(url); box = re.findall(r'<div class="pc-box"[^>]*>(.*?)</div>', t, re.S)
    body = '\n'.join(filter(None, (text(p) for p in re.findall(r'<p[^>]*>(.*?)</p>', box[0], re.S)))) or text(box[0])
    sec = [m for m in re.findall(r'<section id="pc-s\d+".*?</section>', t, re.S) if 'الأدلــــة' in m or 'الأدلة' in strip(text(m))[:40]]
    CARD[lang, c] = (text(re.search(r'<h1[^>]*>(.*?)</h1>', t, re.S)[1]), body, text(re.sub(r'<svg.*?</svg>|<button.*?</button>|<h2.*?</h2>', ' ', sec[0], flags=re.S)) if sec else '')
    return CARD[lang, c]
parts_of = lambda title: [strip(p).strip() for p in re.split(r'\s[-–]\s', title)]

def gz(data):
    raw = json.dumps(data, ensure_ascii=False, separators=(',', ':')).encode()
    out = gzip.compress(raw, 9, mtime=0); assert out[3] == 0 and out[4:8] == b'\0' * 4
    return out

# ---------------------------------------------------------------- 1. the list
old = json.load(open(RES + 'Names/waqar_names.json', encoding='utf-8')); byname = {n['name']: n for n in old['names']}; byid = {n['id']: n for n in old['names']}
ids = list(dict.fromkeys(re.findall(r'/ar/browse/term/(\d+)', get(f'{TE}/ar/browse/category/758'))))
many([f'{TE}/ar/browse/term/{i}' for i in ids]); terms = [term_page(i) for i in ids]
assert len(terms) == 98 and all(t['meaning'] and t['full'] for t in terms)
for t in terms: assert letters(t['plain']) == letters(t['full']), t['plain']
page = {t['plain']: t for t in terms}
book = [re.sub(r'<(script|style).*?</\1>', '', open(f, encoding='utf-8').read(), flags=re.S) for f in BOOK]
flat = [norm(re.sub(r'[١٢٣٤٥٦٧٨٩٠]', ' ', html.unescape(re.sub(r'<[^>]+>', ' ', b)))) for b in book]
qlist = flat[0][flat[0].index(norm('فمن كتاب الله تعالى:')):]; qlist = re.findall(r'[ا-ي]+', qlist[:qlist.index(norm('تحميل الصفحة التالية'))])[4:]
slist = flat[1][flat[1].index(norm('ومن سنة رسول الله صلى الله عليه وسلم:')):]; slist = re.findall(r'[ا-ي]+', slist[:slist.index(norm('هذا ما اخترناه'))])[8:]
assert qlist == [norm(n['name']) for n in old['names'][:81]] and slist == [norm(n['name']) for n in old['names'][81:]], (qlist, slist)
C = collections.OrderedDict(); C['listEqualsBook'] = [len(qlist), len(slist)]
assert norm('المتعال والمتعالي اسم واحد') in norm(re.search(r'id="t_fawaed">(.*?)</span>', get(f"{TE}/ar/browse/term/{page['المتعال']['id']}"), re.S)[1])
for n, c in SHARED.items(): assert n in [p for p in parts_of(card('ar', c)[0])], n
def tafsir(p):
    for v in json.loads(get(TAFSIR.format(p[0])))['result']:
        if (int(v['sura']), int(v['aya'])) == p: assert v['translation'].strip(); return v['translation']
    raise KeyError(p)

ours = []
names, notes, corrected, verse_rows, evidence_source = [], collections.defaultdict(list), [], [], []
for was in old['names']:
    n = was['name']; sunnah = was['id'] > 81; t = page.get(n) or page.get(OTHER_PAGE.get(n)); c = SHARED.get(n)
    x = {'id': was['id'], 'name': n, **({'nameFull': t['full']} if t and n in page else {}), 'latin': was['latin'], 'listedFrom': 'sunnah' if sunnah else 'quran'}
    good, related = [], []
    if t: url, site, evidence = f'{TE}/ar/browse/term/{t["id"]}', 'TerminologyEnc.com', t['evidence']
    elif c: url, site, evidence = f'{IE}/ar/enc/104/card/{c}', 'IslamEnc.com', card('ar', c)[2].translate({ord('﴿'): '{', ord('﴾'): '}'})
    else: url = site = None; evidence = ''
    for raw, places, quote, fixed in references(evidence, bool(t)):
        hit = [p for p in places if word_of(n, p)[0]]
        if c and not (hit and not fixed): continue          # a shared card also gives the other name's verses
        if fixed: corrected.append({'name': n, 'written': raw, 'quote': quote, 'found': places, 'url': url})
        for p in places:
            kind, word = word_of(n, p)
            if (n, *p) in NOT_IN_HAFS: kind, word = '', ''
            if sunnah and kind: kind = 'listed as Sunnah'
            if kind and not sunnah and p not in good: good.append(p)
            elif not (kind and not sunnah) and p not in related:
                if len(places) > 1 and hit and not kind: continue     # the neighbour verse of a two-verse quote
                related.append(p)
            else: continue
            verse_rows.append({'name': n, 'surah': p[0], 'ayah': p[1], 'nameInVerse': kind or 'no', 'word': word})
    x['verses'] = [{'surah': s, 'ayah': a, 'tafsir': tafsir((s, a)), 'from': site} for s, a in good]
    for v in was['verses']:                # ours stay only when the name's own word stands in the verse
        p = (v['surah'], v['ayah'])
        if p in good: continue
        kind, word = word_of(n, p)
        ours.append({'name': n, 'surah': p[0], 'ayah': p[1], 'nameInVerse': kind or 'no', 'word': word, 'kept': kind == 'exact'})
        if kind == 'exact': x['verses'].append({'surah': p[0], 'ayah': p[1], 'tafsir': tafsir(p), 'from': 'app'})
    if site:
        x.update(meaning=t['meaning'] if t else card('ar', c)[1], meaningSource=site, source=site, url=url)
        if c: x['meaningSharedWith'] = [q for q in parts_of(card('ar', c)[0]) if q != n]
        if n in OTHER_PAGE: x['meaningPageName'] = OTHER_PAGE[n]
    if related: x['relatedVerses'] = [{'surah': s, 'ayah': a} for s, a in related]
    if n in HADITH:
        hid, needle = HADITH[n]; h = json.loads(get(f'{HE}/api/v1/hadeeths/one/?language=ar&id={hid}'))
        assert sunnah and norm(needle) in norm(h['hadeeth']), n
        x.update(hadith=h['hadeeth'], hadithSource=f"{h['attribution']}\nالدرجة: {h['grade']}\nالمصدر: HadeethEnc.com", hadithGrade=h['grade'],
                 hadithAttribution=h['attribution'], hadithId=hid, hadithUrl=f'{HE}/ar/browse/hadith/{hid}')
    if n in PAGE_HADITH:
        assert sunnah and t['evidence'].count(PAGE_HADITH[n]) == 1, n
        a = t['evidence'].index(PAGE_HADITH[n]); b = t['evidence'].index(')', a); quote, after = t['evidence'][a + 1:b], t['evidence'][b + 1:].strip()
        assert letters(n)[2:] in letters(quote)
        x.update(hadith=quote, hadithSource=f'{after}\nالمصدر: TerminologyEnc.com', hadithAttribution=after, hadithUrl=url)
    x.update({k: was[k] for k in ('photo', 'tint', 'veil', 'photoSource')})
    names.append(x)
    if site: evidence_source.append({'id': x['id'], 'name': n, 'evidence': t['evidence'] if t else card('ar', c)[2], 'url': url})
assert [x['id'] for x in names] == list(range(1, 100)) and len({x['photo'] for x in names}) == 99

v2 = {'version': 2, 'reviewed': True, 'listSource': LIST,
      'reviewedBy': 'The list: Ibn Uthaymin, al-Qawaid al-Muthla, Islamic University of Madinah. The texts: as published by the IslamHouse sites (TerminologyEnc.com, IslamEnc.com, HadeethEnc.com); At-Tafsir Al-Muyassar by the King Fahd Complex.',
      'note': "Ibn Uthaymin's 99 names, 81 from the Quran and 18 from the Sunnah. `meaning` is the published explanation; `meaningSharedWith`: the page explains these names together. "
              "`verses` holds the source's verses with the name's word in them, then (`from`: app) the app's earlier verses with the name's own word in them; `relatedVerses` (not for display) are the source's other verses. Ayat are kept as surah and ayah only. Texts are quoted, never edited.",
      'tafsirName': 'التفسير الميسر', 'tafsirSource': 'مجمع الملك فهد لطباعة المصحف الشريف', 'tafsirVersion': '1.0.1', 'tafsirFrom': 'https://quranenc.com/api/v1/translation/sura/arabic_moyassar/{surah}',
      'downloaded': DAY, 'firstDay': old['firstDay'], 'firstName': old['firstName'], 'names': names}
open(f'{HERE}/waqar_names_v2.json', 'w', encoding='utf-8').write(json.dumps(v2, ensure_ascii=False, indent=1) + '\n')
json.dump(evidence_source, open(f'{HERE}/evidence_source.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)

# ---------------------------------------------------------------- 2. the old file against the official tafsir
diff, total, gone = [], 0, []
for n in old['names']:
    now = next((x for x in names if x['name'] == n['name']), None)
    for v in n['verses']:
        total += 1; p = (v['surah'], v['ayah'])
        if v['tafsir'] != tafsir(p): diff.append({'name': n['name'], 'surah': p[0], 'ayah': p[1], 'old': v['tafsir'], 'official': tafsir(p), 'onlySpaces': v['tafsir'].split() == tafsir(p).split()})
        if now and p not in [(w['surah'], w['ayah']) for w in now['verses']]: gone.append({'name': n['name'], 'surah': p[0], 'ayah': p[1], 'nameInVerse': word_of(n['name'], p)[0] or 'no'})
C['oldTafsirs'] = total; C['oldTafsirsDifferent'] = len(diff)
C['oldTafsirsDifferentLettersOnly'] = sum(letters(d['old']) != letters(d['official']) for d in diff)

# ---------------------------------------------------------------- 3. translations
langs = {}
for m in re.finditer(r'<a href="/([a-z]+)/enc/104" hreflang.*?</a>', get(f'{IE}/en/enc/104'), re.S):
    nat = re.search(r'lm-native"[^>]*>(.*?)<', m[0]); loc = re.search(r'lm-local"[^>]*>(.*?)<', m[0])
    native = html.unescape(nat[1]).replace('\u2060', '').strip(); langs[m[1]] = (native, html.unescape(loc[1]).replace('\u2060', '').strip() if loc else native)
pagename = {n: OTHER_PAGE.get(n, n) for n in (x['name'] for x in names) if OTHER_PAGE.get(n, n) in page}   # our name -> their page
ident = {x['name']: x['id'] for x in names}
arabic = {t['plain']: t['meaning'] for t in terms}; ARSET = {strip(v) for v in arabic.values()} | {strip(card('ar', c)[1]) for c in SHARED.values()}
sets, lacking = {}, {}
for lang in terms[0]['tr']:
    items = {str(ident[n]): {'name': page[p]['tr'][lang].get('title', ''), 'meaning': page[p]['tr'][lang].get('brief_expl', '')} for n, p in pagename.items() if lang in page[p]['tr']}
    for n, c in SHARED.items():
        k = card(lang, c)
        if k and lang not in ONE_NAME.get(n, '').split():
            items[str(ident[n])] = {'name': k[0], 'meaning': k[1], 'source': 'IslamEnc.com', 'url': f'{IE}/{lang}/enc/104/card/{c}', 'sharedWith': [q for q in parts_of(card('ar', c)[0]) if q != n]}
    sets[lang] = ('TerminologyEnc.com', f'{TE}/{lang if lang in "en ur id tr ru zh fa pt bn hi tl".split() else "en"}/browse/category/758', items,
                  re.sub(r'^.*?:\s*', '', text(re.search(r'<h1>(.*?)</h1>', get(f'{TE}/en/browse/category/758'), re.S)[1])))
def cards(lang):
    out = {}
    for p in range(1, 8):
        f = path(f'{IE}/{lang}/enc/104' + (f'?page={p}' if p > 1 else ''))
        if os.path.exists(f): out.update({c: text(x) for c, x in re.findall(rf'<a[^>]*href="/{lang}/enc/104/card/(\d+)"[^>]*>(.*?)</a>', open(f, encoding='utf-8').read(), re.S)})
    return out
single = {}; shared = {}
for c, title in cards('ar').items():
    t = get(f'{IE}/ar/enc/104/card/{c}'); title = text(re.search(r'<h1[^>]*>(.*?)</h1>', t, re.S)[1])
    parts = [letters(p) for p in re.split(r'\s[-–]\s', title)]
    for n in ident:
        if letters(OTHER_PAGE.get(n, n)) in parts: (single if len(parts) == 1 else shared).setdefault(n, []).append(c)
C['islamencArabicCards'] = len(cards('ar')); C['islamencOnlyShared'] = {n: shared[n] for n in ident if n not in single and n in shared}; C['islamencMissing'] = [n for n in ident if n not in single and n not in shared]
for lang in langs:
    have = cards(lang) if lang not in ('ar',) and lang not in sets else {}
    if not have: continue
    items = {}
    for n in ident:
        c = next((c for c in single.get(n, []) if c in have), None); both = c is None
        c = c or next((c for c in C['islamencOnlyShared'].get(n, []) if c in have), None)
        k = card(lang, c) if c and lang not in ONE_NAME.get(n, '').split() else None
        if not k: continue
        items[str(ident[n])] = {'name': k[0], 'meaning': k[1]}
        if both: items[str(ident[n])]['sharedWith'] = [q for q in parts_of(card('ar', c)[0]) if q != n]
    title = re.search(r'<title>(.*?)</title>', get(f'{IE}/{lang}/enc/104'), re.S)
    h1 = re.search(r'<h1[^>]*>(.*?)</h1>', get(f'{IE}/{lang}/enc/104'), re.S)
    sets[lang] = ('IslamEnc.com', f'{IE}/{lang}/enc/104', items, text((h1 or title)[1]))
    if len(items) < 60: lacking[lang] = {'cardsListed': len(have)}
byidname = {x['id']: x['name'] for x in names}
os.makedirs(f'{HERE}/names', exist_ok=True)
for f in os.listdir(f'{HERE}/names'): os.remove(f'{HERE}/names/{f}')
index, C['languages'], C['left out'] = [], {}, lacking
english = {k: v['meaning'] for k, v in sets['en'][2].items()}
for lang, (source, url, items, title) in sorted(sets.items()):
    bad = {}
    for k, v in items.items():
        if not v['name'] or not v['meaning']: bad[k] = 'empty'
        elif strip(v['meaning']) in ARSET: bad[k] = 'still Arabic'
        elif lang != 'en' and v['meaning'] == english.get(k): bad[k] = 'still English'
    items = {k: items[k] for k in sorted(items, key=int) if k not in bad}
    miss = [byidname[i] for i in sorted(byidname) if str(i) not in items]
    if len(items) < 99 * .9:
        lacking.setdefault(lang, {}).update(names=len(items), problems=collections.Counter(bad.values())); continue
    direction = 'rtl' if lang in RTL else 'ltr'; file = f'names/{lang}-{DAY}.json.gz'
    data = gz({'language': lang, 'dir': direction, 'source': source, 'url': url, 'version': DAY, 'items': items}); open(f'{HERE}/{file}', 'wb').write(data)
    native, eng = langs[lang]
    index.append({'id': f'names_{lang}', 'language': lang, 'native': native, 'english': eng, 'dir': direction, 'title': title, 'version': DAY, 'lastUpdate': 0, 'publisher': source,
                  'source': source, 'url': url, 'file': file, 'bytes': len(data), 'sha256': hashlib.sha256(data).hexdigest(), 'default': True})
    C['languages'][lang] = {'source': source, 'names': len(items), 'missing': miss, 'problems': bad, 'sharedCards': sum('sharedWith' in v for v in items.values()), 'fromIslamEnc': sum('source' in v for v in items.values())}
json.dump(index, open(f'{HERE}/index-names.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)

# ---------------------------------------------------------------- 4. checks on the files as written
W = json.load(open(f'{HERE}/waqar_names_v2.json', encoding='utf-8')); k = 0
for x in W['names']:
    for v in x['verses']: assert (v['surah'], v['ayah']) in V and v['tafsir'] == tafsir((v['surah'], v['ayah'])); k += 1
    for v in x.get('relatedVerses', []): assert (v['surah'], v['ayah']) in V
    n = x['name']; o = byname[n]
    assert x.get('meaning') == (page[pagename[n]]['meaning'] if n in pagename else card('ar', SHARED[n])[1] if n in SHARED else None) and os.path.exists(f"{RES}Names/{x['photo']}.webp")
    assert all(x[f] == o[f] for f in ('id', 'name', 'latin', 'photo', 'tint', 'veil', 'photoSource'))
    if x['id'] <= 81: assert x['verses'] and 'hadith' not in x
    else: assert not x['verses']
for i in index:
    b = open(f"{HERE}/{i['file']}", 'rb').read(); d = json.loads(gzip.decompress(b))
    assert hashlib.sha256(b).hexdigest() == i['sha256'] and len(b) == i['bytes'] and len(d['items']) == C['languages'][i['language']]['names'] and set(d['items']) <= {str(x['id']) for x in names}
uth = lambda p: re.sub('[اوي]', '', letters(V[p][1].replace('ٱ', 'ا')))
for r in verse_rows:
    if r['word'] and skeleton(r['word']) not in uth((r['surah'], r['ayah'])): r['uthmani'] = 'not found'
C['wordNotFoundInUthmaniToo'] = [r for r in verse_rows if 'uthmani' in r]
C['verses'] = k; C['versesTafsirEqual'] = k; C['namesWithVerses'] = sum(bool(x['verses']) for x in names); C['namesWithHadith'] = sum('hadith' in x for x in names)
C['namesWithNeither'] = [x['name'] for x in names if not x['verses'] and 'hadith' not in x]
C['namesWithoutMeaning'] = [x['name'] for x in names if 'meaning' not in x]; C['meaningFrom'] = dict(collections.Counter(x.get('source', 'none') for x in names)); C['meaningShared'] = {x['name']: x['meaningSharedWith'] for x in names if 'meaningSharedWith' in x}
C['nameInVerse'] = dict(collections.Counter(r['nameInVerse'] for r in verse_rows))
C['corrected'] = corrected; C['notWord'] = [r for r in verse_rows if r['nameInVerse'] != 'exact']; C['ourVerses'] = ours; C['versesFrom'] = dict(collections.Counter(v['from'] for x in names for v in x['verses']))
C['namesFrom'] = {'verse': [x['name'] for x in names if x['verses']], 'hadithEnc': [x['name'] for x in names if 'hadithId' in x], 'hadithOfTheirPage': [x['name'] for x in names if 'hadith' in x and 'hadithId' not in x]}
C['latinOfSourceDiffers'] = sum(re.split(r'\s*\(', t['tr']['en']['title'])[0].strip() != byname[t['plain']]['latin'] for t in terms if t['plain'] in byname)
json.dump({**C, 'verseRows': verse_rows, 'tafsirDifferences': diff}, open(f'{HERE}/checks.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)

# ---------------------------------------------------------------- 5. the facts for the owner
exec(open(f'{HERE}/review_ar.py', encoding='utf-8').read())
if __name__ == '__main__': print(json.dumps({k: v for k, v in C.items()}, ensure_ascii=False, indent=1, default=str))
