#!/usr/bin/env python3
"""Manual catalog-only metadata fetch. Never accesses or downloads audio URLs.
Run when network is available, then manually audit candidates. No IDs guessed.
"""
import json,sys,urllib.request,datetime,unicodedata,re
from pathlib import Path
URL='https://www.mp3quran.net/api/v3/reciters?language=ar'
APPROVED=['ياسر الدوسري','عمر بن ضياء','هزاع البلوشي','ماهر المعيقلي','عبدالله البعيجان']
def norm(s):
 s=''.join(c for c in s if not unicodedata.combining(c) and c!='ـ')
 return ' '.join(s.replace('أ','ا').replace('إ','ا').replace('آ','ا').replace('ى','ي').split())
try:
 req=urllib.request.Request(URL,headers={'Accept':'application/json','User-Agent':'WAQAR-Catalog-Preflight/1.0'})
 with urllib.request.urlopen(req,timeout=20) as r:
  content_type=r.headers.get('content-type',''); data=r.read(8_000_001)
  if r.status != 200 or 'json' not in content_type or len(data)>8_000_000: raise ValueError('invalid response')
 raw=json.loads(data); records=raw.get('reciters')
 if not isinstance(records,list) or not records: raise ValueError('invalid reciters array')
 report={'checked_utc':datetime.datetime.now(datetime.timezone.utc).isoformat(),'provider_url':URL,'type':'LIVE_METADATA_NO_AUDIO','reciters':[]}
 for name in APPROVED:
  matches=[r for r in records if isinstance(r,dict) and norm(str(r.get('name','')))==norm(name)]
  item={'name_ar':name,'matches':[],'status':'not_found' if not matches else ('ambiguous' if len(matches)>1 else 'listed')}
  for r in matches:
   item['matches'].append({'id':r.get('id'),'source_name':r.get('name'),'moshaf':[{'id':m.get('id'),'name':m.get('name'),'surah_list':m.get('surah_list'),'surah_total':m.get('surah_total'),'server':m.get('server')} for m in (r.get('moshaf') or []) if isinstance(m,dict)]})
  report['reciters'].append(item)
 dest=Path(__file__).resolve().parents[1]/'LIVE_CATALOG_CANDIDATES_REVIEW_REQUIRED.json'
 dest.write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
 print('Metadata retrieved. Review and verify before use:',dest)
except Exception as ex:
 print('Live API unavailable; no guessed IDs will be used:',type(ex).__name__,str(ex),file=sys.stderr)
 sys.exit(1)
