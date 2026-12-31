"""Builds App/Resources/Hadith/waqar_hadiths.json, which the iPhone and Android apps both read (D289).

Every text is copied letter for letter from the files HadeethEnc.com's API gave (candidates.json, extra.json). A hadith is only
divided, never changed: `intro` + `quote` + `after` is the published text, whole.
Usage, from the root: python3 docs/enc-tools/hadith/build_hadith.py <categories list json>
"""
import json, sys

ROOT = 'progressive/phase-08/WaqarXcodeStarter/App/Resources/Hadith/waqar_hadiths.json'
TOPICS = ['فقه الأخلاق', 'الآداب الشرعية', 'فقه الأدعية والأذكار', 'الفضائل', 'الرقائق والمواعظ', 'فقه العبادات', 'العقيدة']


def path(cats, i):
    out = []
    while i in cats:
        out.append(cats[i]['title'])
        i = cats[i].get('parent_id')
    return out


def parts(text):
    """The narrator's words, the Prophet's words and what follows them; the text whole when it is not one quotation."""
    if text.count('«') == 1 and text.count('»') == 1 and not text[text.index('»') + 1:].strip(' .\n'):
        a, b = text.index('«'), text.index('»') + 1
        return text[:a], text[a:b], text[b:]
    return '', text, ''


def main(categories):
    cats = {c['id']: c for c in json.load(open(categories, encoding='utf-8'))}
    pick = json.load(open('docs/enc-tools/hadith/selection.json', encoding='utf-8'))
    source = {int(h['id']): h for f in ('docs/handoff/hadith-of-the-day/candidates.json', 'docs/enc-tools/hadith/extra.json')
              for h in json.load(open(f, encoding='utf-8'))['hadeeths']}
    ids = pick['general'] + pick['friday'] + list(pick['days'].values())
    assert len(ids) == len(set(ids))
    hadiths = []
    for i in ids:
        h = source[i]
        intro, quote, after = parts(h['hadeeth'])
        assert intro + quote + after == h['hadeeth'] and h['grade'] == 'صحيح' and h['explanation'].strip()
        titles = {t for c in h['categories'] for t in path(cats, c)}
        hadiths.append({'id': i, 'title': h['title'], 'intro': intro, 'quote': quote, 'after': after, 'attribution': h['attribution'],
                        'grade': h['grade'], 'explanation': h['explanation'], 'hints': h['hints'] or [], 'reference': h['reference'],
                        'topics': [n for n, t in enumerate(TOPICS) if t in titles]})
    out = {'format': 1, 'reviewed': False, 'source': 'HadeethEnc.com', 'taken': '2026-12-29',
           'note': 'D289. Texts exactly as published. Hidden in store builds until `reviewed` is true or the panel says so.',
           'firstDay': '2027-01-01', 'topics': TOPICS, 'general': pick['general'], 'friday': pick['friday'], 'days': pick['days'],
           'hadiths': hadiths}
    import os
    os.makedirs(os.path.dirname(ROOT), exist_ok=True)
    with open(ROOT, 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, indent=1)
        f.write('\n')
    print(len(hadiths), 'hadiths;', os.path.getsize(ROOT), 'bytes; no topic:', sum(not h['topics'] for h in hadiths),
          '; whole text:', [h['id'] for h in hadiths if not h['intro']][:30],
          '; long quotes:', sum(len(h['quote']) > 330 for h in hadiths))


main(sys.argv[1])
