#!/usr/bin/env python3
"""Zero-dependency WAQAR Phase 01 audit; run from any directory."""
from pathlib import Path
import json,sys,re,struct,hashlib
ROOT = Path(__file__).resolve().parents[1]
errors=[]; checks=[]
def check(cond,msg):
    checks.append((bool(cond),msg))
    if not cond: errors.append(msg)
def load(rel):
    try: return json.loads((ROOT/rel).read_text(encoding='utf-8'))
    except Exception as e: errors.append(f'{rel}: invalid JSON ({e})'); return {}
config=load('config/WAQAR_APPROVED_DECISIONS.json')
notifs=load('config/WAQAR_NOTIFICATION_COPY_AR.json')
roadmap=load('progressive/PHASED_ROADMAP.json')
source=load('research/WAQAR_AUDIO_SOURCE_CATALOG.json')
expect_reciters=['ياسر الدوسري','عمر بن ضياء','هزاع البلوشي','ماهر المعيقلي','عبدالله البعيجان']
check(config.get('recitation',{}).get('approved_reciters_ar')==expect_reciters,'Exactly five owner-approved Quran reciters, in order')
check(config.get('adhan',{}).get('preferred_muezzins_ar')==['ناصر القطامي','ياسر الدوسري'],'Exactly two approved adhan voice preferences')
check(config.get('adhkar',{}).get('morning_evening_counters_daily_auto_reset') is True,'Daily adhkar reset is selected')
check(config.get('adhkar',{}).get('retain_historical_daily_logs') is True,'Adhkar history retained')
check(config.get('khatma',{}).get('page_completion')=='explicit_user_confirmation','Khatma requires user confirmation')
check(config.get('initial_experience',{}).get('home_first') is True,'Home first, no mandatory onboarding')
check(config.get('prayer_tracking',{}).get('field')=='performed yes/no only','Prayer log is performed only')
check(config.get('audio_downloads',{}).get('optional') is True,'Offline audio downloads optional')
n=notifs.get('notifications',[])
check(len(n)==10 and len(set(x.get('id') for x in n))==10,'Exactly 10 distinct approved notification categories')
expected_ids=['adhan','before_prayer','iqama','after_prayer','morning_adhkar','evening_adhkar','daily_quran','last_third','friday','iftar']
check([x.get('id') for x in n]==expected_ids,'Notification IDs and sequence stable')
by_id={x.get('id'):x for x in n}
check(by_id.get('iqama',{}).get('title')=='إقامة صلاة {prayer_name}' and by_id.get('iqama',{}).get('body')=='حان موعد الإقامة، الصلاة الصلاة.','Approved iqama copy exact')
check('إعداداتك' not in str(by_id.get('iqama',{})), 'No technical configuration language in Iqama message')
for x in n:
    try:
        inline=set(re.findall(r'\{([a-z_]+)\}',x['title']+' '+x['body']))
        declared=set(x['variables'])
        check(inline==declared, 'Template token declarations agree: '+x['id'])
    except Exception as e: errors.append(f'notification shape: {e}')
check([x.get('owner_name_ar') for x in source.get('reciters',[])]==expect_reciters,'Reciter source research matches owner selection')
check(len(source.get('adhan_voices',[]))==2,'Two adhan voice research records')
check(all(x.get('audio_file_included') is False for x in source.get('adhan_voices',[])), 'No preapproved adhan file falsely included')
check([x.get('id') for x in roadmap.get('phases',[])]==list(range(1,9)),'Eight phases in progressive order')
for f in ['START_HERE.md','07_PASTE_IN_CLAUDE_CODE.txt','05_DESIGN_TOKENS.json','WAQAR_VISUAL_REFERENCE_SHEET.jpg','branding/Waqar_C_Light_APPROVED_1024.png','ready-for-xcode/Assets.xcassets/AppIcon.appiconset/Contents.json','research/implementation-starter/run_swift_checks.sh']:
    check((ROOT/f).is_file(),f'Critical file exists: {f}')
png=ROOT/'branding/Waqar_C_Light_APPROVED_1024.png'
if png.is_file():
    hdr=png.read_bytes()[:24]
    good=hdr[:8]==b'\x89PNG\r\n\x1a\n' and len(hdr)>=24
    width,height=struct.unpack('>II',hdr[16:24]) if good else (0,0)
    check(good and (width,height)==(1024,1024),'Approved AppIcon PNG is 1024x1024')
refs=list((ROOT/'references').glob('*'))+list((ROOT/'ui-references').glob('*'))
check(sum(x.suffix.lower() in ('.jpg','.jpeg','.png') for x in refs)>=16,'Existing design and reference images retained')
media=[]
for folder in ['research','branding','ready-for-xcode','references','ui-references']:
    media += [str(x.relative_to(ROOT)) for x in (ROOT/folder).rglob('*') if x.is_file() and x.suffix.lower() in ('.mp3','.m4a','.wav','.aac','.caf')]
check(not media,'No unapproved audio media bundled: '+', '.join(media[:3]))
print('WAQAR Phase 01 preflight')
for ok,msg in checks: print(('PASS' if ok else 'FAIL')+': '+msg)
print(f'RESULT: {len(checks)-len(errors)}/{len(checks)} checks passed')
if errors: sys.exit(1)
