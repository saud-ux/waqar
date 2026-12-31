"""First proposal for «حديث اليوم»: which of the candidates stay, and why the others do not.

No text is changed here: the lists hold HadeethEnc.com ids only. The owner decides.
Usage: python3 select_hadith.py candidates.json extra.json selection.json review.html
"""
import html, json, re, sys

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
# from the other categories (worship, belief, virtues of the Quran), chosen to fill the year; texts in extra.json
MORE = [2997, 3013, 3031, 3097, 3138, 3150, 3276, 3354, 3373, 3379, 3441, 3553, 3566, 3599, 4198, 4204, 4252, 4436, 4541,
        4813, 4933, 4969, 5435, 5436, 5443, 5512, 5795, 5805, 5813, 5844, 5862, 5907, 5913, 6015, 6107, 6208, 6215, 6254,
        6263, 6272, 6615, 6828, 8883, 10115, 10119, 10412, 10635, 10947, 11278, 11286, 65000, 65001, 65038, 65039, 65089,
        65090, 65101, 65102, 65116, 65125, 65408, 65695, 65734, 65743, 65744, 65746, 66236, 66269, 66400]
# shown on Fridays, in turn
FRIDAY = [3591, 65753, 3107, 5394, 5433, 10551, 65756, 65761, 65767]
# Hijri month and day -> id; the other days take the general list
DAYS = {'1-1': 11261, '1-9': 65522, '1-10': 66404,
        '9-1': 10107, '9-2': 4196, '9-3': 66270, '9-4': 4498, '9-5': 4438, '9-6': 4525, '9-7': 3738, '9-8': 6105,
        '9-9': 65512, '9-20': 4495, '9-21': 3755, '9-22': 4540, '9-23': 4545, '9-24': 4202, '10-2': 65523,
        '11-29': 8954, '12-1': 6255, '12-2': 2758, '12-3': 65626, '12-4': 2759, '12-8': 4535, '12-9': 8288,
        '12-10': 5400, '12-11': 65519}
MONTHS = {1: 'محرم', 9: 'رمضان', 10: 'شوال', 11: 'ذو القعدة', 12: 'ذو الحجة'}

NAMES = {'same': 'مكرر', 'context': 'لا يُفهم وحده', 'ruling': 'يحتاج شرحًا معه', 'signs': 'في نصه علامة زائدة في الموقع'}


def main(source, extra, out, page):
    first = json.load(open(source, encoding='utf-8'))['hadeeths']
    more = json.load(open(extra, encoding='utf-8'))['hadeeths']
    text = {int(h['id']): h for h in first + more}
    special = set(FRIDAY) | set(DAYS.values())
    assert len(text) == len(first) + len(more), 'an id is in both files'
    assert set(SAME) | set(SAME.values()) | set(CONTEXT) | set(RULING) | set(MORE) | special <= set(text)
    assert not set(CONTEXT) & set(RULING) and not set(FRIDAY) & set(DAYS.values()) and not special & set(MORE)
    for i in set(MORE) | special:
        h = text[i]
        assert h['grade'] == 'صحيح' and re.search('متفق عليه|البخاري|مسلم', h['attribution']), i
        assert not SIGNS.search(h['hadeeth']), i
    drop = {}
    for h in first:
        i = int(h['id'])
        why = ('same' if i in SAME else 'signs' if SIGNS.search(h['hadeeth']) else 'context' if i in CONTEXT
               else 'ruling' if i in RULING else None)
        if why:
            drop[i] = why
    assert not special & set(drop)
    general = [int(h['id']) for h in first if int(h['id']) not in drop and int(h['id']) not in special] + MORE
    # the same words must not come twice, even under two ids
    said = {}
    for i in general + sorted(special):
        words = re.sub('[^ء-ي ]', '', ''.join(re.findall('«([^«»]*)»', text[i]['hadeeth'])) or text[i]['hadeeth'])
        if words in said:
            print('same words:', said[words], i)
        said[words] = i
    # days left for the general list: a year of 355 with the fewest Fridays, none of them on a special day
    need = 355 - 50 - len(DAYS) + 4
    print(len(general), 'general,', len(FRIDAY), 'Friday,', len(DAYS), 'special days,', len(drop), 'dropped; needed at most', need)
    assert len(general) >= need
    json.dump({'general': general, 'friday': FRIDAY, 'days': DAYS, 'drop': drop}, open(out, 'w', encoding='utf-8'), indent=1)

    def card(n, i, note=''):
        h = text[i]
        return (f'<article><p>{html.escape(h["hadeeth"])}</p><small>{n} · {f"<b>{note}</b> · " if note else ""}'
                f'{html.escape(h["attribution"])} · رقمه في الموقع {i}</small></article>')

    def part(title, cards, opened=''):
        return f'<details {opened}><summary>{title} ({len(cards)})</summary>' + '\n'.join(cards) + '</details>'
    day = lambda d: f'{d.split("-")[1]} {MONTHS[int(d.split("-")[0])]}'
    body = ['<h1>حديث اليوم: الاختيار المقترح</h1><p>النص كما نُشر، بلا تغيير. المصدر: HadeethEnc.com</p>',
            part('أيام السنة', [card(n, i) for n, i in enumerate(general, 1)], 'open'),
            part('يوم الجمعة، بالتناوب', [card(n, i) for n, i in enumerate(FRIDAY, 1)]),
            part('أيام خاصة', [card(n, i, day(d)) for n, (d, i) in enumerate(DAYS.items(), 1)]),
            part('المستبعد وسببه', [card(n, i, NAMES[w]) for n, (i, w) in enumerate(drop.items(), 1)])]
    open(page, 'w', encoding='utf-8').write(
        '<!DOCTYPE html><html lang="ar" dir="rtl"><meta charset="utf-8"><meta name="viewport" content="width=device-width">'
        '<title>حديث اليوم</title><style>body{margin:0 auto;padding:20px;max-width:680px;background:#faf6ea;color:#1d3a2b;'
        'font-family:Amiri,"Geeza Pro",serif;font-size:20px;line-height:1.9}h1{font-size:26px}summary{font-size:22px;padding:12px 0}'
        'article{border-top:1px solid #d9c79a;padding:10px 0}article p{margin:0;overflow-wrap:anywhere}small{color:#7a5a22;font-size:15px}'
        '</style>' + '\n'.join(body) + '</html>')


main(*sys.argv[1:])
