"""First proposal for «حديث اليوم»: which of the candidates stay, and why the others do not.

No text is changed here: the lists hold HadeethEnc.com ids only. The owner decides.
Usage: python3 select_hadith.py candidates.json selection.json review.html
"""
import collections, html, json, re, sys

# dropped id -> the id kept in its place (same hadith, or nearly the same words)
SAME = {3596: 3057, 3598: 3056, 66520: 4717, 66521: 4319, 66523: 4559, 66524: 65018, 66537: 65124, 5340: 5545,
        58122: 5356, 65991: 5440, 5020: 3592, 3261: 6334, 58257: 5327, 65184: 3314, 65179: 8350, 65008: 3418,
        66387: 3586, 3133: 3358, 65947: 58112, 65996: 5356}
# cannot be understood alone, or its point is in a long story
CONTEXT = [3014, 3305, 3597, 3601, 3656, 3688, 3728, 4290, 4294, 4925, 4927, 5327, 5445, 5469, 5734, 5736, 6390,
           10548, 10971, 11206, 11296, 11300, 58128, 58131, 65062, 65069, 65105, 65112, 65121, 65373, 65471, 65612,
           65693, 65703, 65850, 65854, 65858, 65998, 66080, 66094, 66096, 66099, 66214, 66294, 66300, 66326]
# a ruling or a matter that needs its explanation beside it, not a daily card
RULING = [2981, 2985, 2986, 2989, 3079, 3184, 3407, 3445, 3507, 3745, 3775, 3792, 4521, 5034, 5347, 5349, 5442, 5450,
          5830, 5961, 6379, 6407, 6987, 6988, 8873, 8895, 8904, 8946, 58245, 58261, 65022, 65175, 65185, 65221, 65711,
          65959, 66101, 66111, 66183, 66278, 66287, 66288]
# signs in the published text to report to HadeethEnc.com; not used until corrected there
SIGNS = re.compile(r'[@*]|««|»»')
FRIDAY = [3591, 65753]

NAMES = {'same': 'مكرر', 'context': 'لا يُفهم وحده', 'ruling': 'يحتاج شرحًا معه', 'signs': 'في نصه علامة زائدة في الموقع'}


def main(source, out, page):
    items = json.load(open(source, encoding='utf-8'))['hadeeths']
    ids = {int(h['id']) for h in items}
    listed = set(SAME) | set(SAME.values()) | set(CONTEXT) | set(RULING) | set(FRIDAY)
    assert listed <= ids, sorted(listed - ids)
    assert not set(CONTEXT) & set(RULING)
    keep, drop = [], []
    for h in items:
        i = int(h['id'])
        why = ('same' if i in SAME else 'signs' if SIGNS.search(h['hadeeth']) else 'context' if i in CONTEXT
               else 'ruling' if i in RULING else None)
        (drop if why else keep).append((h, why))
    json.dump({'keep': [int(h['id']) for h, _ in keep], 'friday': FRIDAY,
               'drop': {h['id']: why for h, why in drop}, 'same': SAME}, open(out, 'w', encoding='utf-8'), indent=1)

    def card(n, h, why):
        note = f'<b>{NAMES[why]}</b> · ' if why else ''
        return (f'<article><p>{html.escape(h["hadeeth"])}</p><small>{n} · {note}{html.escape(h["attribution"])} · '
                f'رقمه في الموقع {h["id"]}</small></article>')
    body = [f'<h1>حديث اليوم: الاختيار الأول</h1><p>المقترح {len(keep)} حديثًا، والمستبعد {len(drop)}. '
            'النص كما نُشر. المصدر: HadeethEnc.com</p>',
            f'<details open><summary>المقترح ({len(keep)})</summary>', *[card(n, h, w) for n, (h, w) in enumerate(keep, 1)],
            f'</details><details><summary>المستبعد وسببه ({len(drop)})</summary>',
            *[card(n, h, w) for n, (h, w) in enumerate(drop, 1)], '</details>']
    open(page, 'w', encoding='utf-8').write(
        '<!DOCTYPE html><html lang="ar" dir="rtl"><meta charset="utf-8"><meta name="viewport" content="width=device-width">'
        '<title>حديث اليوم</title><style>body{margin:0 auto;padding:20px;max-width:680px;background:#faf6ea;color:#1d3a2b;'
        'font-family:Amiri,"Geeza Pro",serif;font-size:20px;line-height:1.9}h1{font-size:26px}summary{font-size:22px;padding:12px 0}'
        'article{border-top:1px solid #d9c79a;padding:10px 0}article p{margin:0;overflow-wrap:anywhere}small{color:#7a5a22;font-size:15px}'
        '</style>' + '\n'.join(body) + '</html>')
    print(len(keep), 'kept;', dict(collections.Counter(w for _, w in drop)))
    print('signs:', [h['id'] for h in items if SIGNS.search(h['hadeeth'])])
    print('friday kept:', [i for i in FRIDAY if i in {int(h['id']) for h, _ in keep}])
    lost = [k for k in SAME.values() if k not in {int(h['id']) for h, _ in keep}]
    print('kept twin itself dropped:', lost)


main(*sys.argv[1:])
