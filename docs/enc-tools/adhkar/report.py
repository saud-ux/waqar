"""COVERAGE.md, all plain facts taken from the build itself."""
from build_adhkar import *
def write(DATE,items,quran,todo,got,rejected,srcs,table):
    N=len(todo); A={i['id']:i for i in items}; o=[]; p=o.append
    good=[t for t in table if not t[3]]
    p(f'# Meanings of the adhkar: coverage ({DATE})\n')
    p(f'The app has {len(items)} adhkar: {len(quran)} are Quran passages (item `{{"quran":"s:a-b"}}`, several passages joined with a comma), {N} are adhkar for the books.')
    p(f'Published files: {len(good)} languages. Languages under 30% are in `below-30-percent/`, not in the index.\n')
    p('| language | English name | covered / total | % | evening notes | file | books used (our id: count) |'); p('|---|---|---|---|---|---|---|')
    for l,m,n,low,bk,notes in table:
        c=collections.Counter(e['b'] for e in got[l].values())
        p(f"| {l} | {m['english']} | {n}/{N} | {100*n//N} | {notes} | {'under 30%, not published' if low else f'out/{l}-{DATE}.json.gz'} | {', '.join(f'{b}: {k}' for b,k in c.most_common())} |")
    langs=[t[0] for t in good]
    p('\n## Adhkar that no source covers in any published language\n')
    none=[i for i in todo if not any(i['id'] in got[l] for l in langs)]
    for i in none: p(f"- `{i['id']}` {i['ar']}")
    p('\n## Adhkar covered only in some of the published languages\n')
    for i in todo:
        have=[l for l in langs if i['id'] in got[l]]
        if have and len(have)<len(langs):
            miss=[l for l in langs if l not in have]
            p(f"- `{i['id']}` {len(have)}/{len(langs)}: "+('only '+' '.join(have) if len(have)<=len(miss) else 'not in '+' '.join(miss)))
    p('\n## Near misses (not used): the closest phrase of the main books where the words are not the same\n')
    for i in todo:
        c0=app_split(i['ar'])[0]; best=None
        for b,rows in srcs:
            if b not in (12306,819,12290,1170,772,861): continue
            if b in(12306,819) and any(e.get('b')==b for l in got for k,e in got[l].items() if k==i['id']): best=None; break
            for r in rows:
                if r['type']!='paragraph' or not r.get('core'): continue
                w=r['core'].split()
                if len(w)>4*len(c0.split())+12: continue
                s=difflib.SequenceMatcher(None,c0.split(),w,autojunk=False)
                if s.quick_ratio()<.6 or s.ratio()<.6: continue
                if best is None or s.ratio()>best[0]: best=(s.ratio(),b,r['id'],r['ar'])
        if best and best[0]<1: p(f"- `{i['id']}` ({best[0]:.2f})\n  - app: {i['ar']}\n  - book {best[1]}, phrase {best[2]}: {best[3]}")
        elif best: p(f"- `{i['id']}` same words, but the phrase in book {best[1]} ({best[2]}) carries another count or time: {best[3]}")
    p('\n## Counts and notes inside the translations\n')
    p('The books print the count after the dhikr, and so does the Arabic of the app in most of these. The translation then ends (Turkish: begins) with the count.')
    for i in todo:
        ls=[l for l in langs if got[l].get(i['id'],{}).get('note')]
        if ls: p(f"- `{i['id']}` app repeat {i['c']}; note of the source: «{got[ls[0]][i['id']]['note']}»; {'all '+str(len(ls)) if len(ls)>12 else ' '.join(ls)} languages"+('' if app_split(i['ar'])[1] else '; **the Arabic of the app has no such note**'))
    p('\n## Left out by hand (rejected-by-hand.json)\n')
    for b,l,i,w in json.load(open(os.path.join(HERE,'rejected-by-hand.json'),encoding='utf-8')): p(f'- book {b}, {l}, {i}: {w}')
    for b,l,i,w in sorted(set(PDFLOG)): p(f'- book {b} (PDF), {l}, {i}: {w}')
    p('\n## Translations of the books that could not be separated from their footnotes (not used), by book and language\n')
    c=collections.Counter((r[0],r[2]) for r in rejected)
    for (b,l),n in sorted(c.items(),key=str): p(f'- {b} {l}: {n}')
    open(os.path.join(HERE,'COVERAGE.md'),'w',encoding='utf-8').write('\n'.join(o)+'\n')
    for t in table: print(t[0],t[2],'LOW' if t[3] else '',[ (b['id'],b['title'][:50],b['url']) for b in t[4]] if not t[3] else '')
