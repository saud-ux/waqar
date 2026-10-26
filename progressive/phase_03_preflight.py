#!/usr/bin/env python3
from pathlib import Path
import json,hashlib,sys
R=Path(__file__).resolve().parents[1]
errs=[]; checks=0

def chk(condition,note):
 global checks
 checks+=1
 print(('PASS ' if condition else 'FAIL ')+note)
 if not condition: errs.append(note)

r=json.loads((R/'progressive/PHASED_ROADMAP.json').read_text(encoding='utf-8'))
chk(next(x for x in r['phases'] if x['id']==3)['status']=='completed_and_tested', 'Phase 03 marked completed')
roster=json.loads((R/'progressive/phase-03/WAQAR_APPROVED_AUDIO_ROSTER.json').read_text(encoding='utf-8'))
chk([x['name_ar'] for x in roster['reciters']]==['ياسر الدوسري','عمر بن ضياء','هزاع البلوشي','ماهر المعيقلي','عبدالله البعيجان'],'Approved five reciters remain in order')
chk(all(x['api_id'] is None for x in roster['reciters']),'Unknown IDs never invented in owner roster')
chk([x['name_ar'] for x in roster['adhan_voices']]==['ناصر القطامي','ياسر الدوسري'],'Adhan choices remain separate')
chk((R/'progressive/phase-03/Fixtures/OFFICIAL_DOC_EXAMPLE_HAZZA_NOT_LIVE.json').is_file(),'Documented example available without claiming live data')
protected=json.loads((R/'progressive/PHASE_03_PRESERVED_ASSET_SHA256.json').read_text(encoding='utf-8'))
for name,digest in protected.items():
 f=R/name
 chk(f.exists() and hashlib.sha256(f.read_bytes()).hexdigest()==digest,'Protected content unchanged: '+name)
chk(not list(R.rglob('*.mp3')) and not list(R.rglob('*.m4a')) and not list(R.rglob('*.caf')), 'No uncleared recordings bundled')
print(f'PHASE 03 preflight: {checks-len(errs)}/{checks} checks passed')
if errs: sys.exit(1)
