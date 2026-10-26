#!/usr/bin/env python3
from pathlib import Path
import json
r=Path(__file__).resolve().parents[1]
s=json.loads((r/'data/waqar_adhkar_candidates_ar.json').read_text(encoding='utf-8'))
p=json.loads((r/'data/public_release.json').read_text(encoding='utf-8'))
cs={c['id']:c['hisnChapterNumber'] for c in s['categories']}
assert len(s['entries'])>=29 and len(cs)>=12
assert len(set(x['id'] for x in s['entries']))==len(s['entries'])
assert not p['entries']
for x in s['entries']:
 assert x['categoryId'] in cs and x['source']['chapterNumber']==cs[x['categoryId']],x['id']
 assert 0<x['repeatCount']<=1000
 assert (x['bodyAr'] is None) != (x['quranRef'] is None)
 assert x['review']['textStatus']=='pending' and x['review']['repeatStatus']=='pending'
 assert x['rights']['status']=='pending_written_permission' and not x['publishApproved']
 assert x['source']['governmentReference']=='https://risala.prh.gov.sa/ar/content/51'
 assert x['source']['secondaryGovernmentReference']=='https://ebook.moia.gov.sa/lib/book/77'
print('PASS: {} candidate entries, {} chapters/categories, 0 released; no unapproved content'.format(len(s['entries']),len(cs)))
