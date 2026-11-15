#!/usr/bin/env python3
"""Offline WAQAR handoff checks; does NOT confer content licenses or validate live APIs."""
import csv, json, pathlib, sys

root = pathlib.Path(__file__).resolve().parents[2]
errors = []

def check(condition, message):
    if not condition: errors.append(message)

for relative in [
    'branding/Waqar_C_Light_APPROVED_1024.png',
    'references/02_HOME_LAYOUT_REFERENCE_original_user_image.jpeg',
    'config/WAQAR_APPROVED_DECISIONS.json',
    'config/WAQAR_NOTIFICATION_COPY_AR.json',
    'research/WAQAR_AUDIO_SOURCE_CATALOG.json',
    'research/CONTENT_CLEARANCE_TEMPLATE.csv',
    'research/implementation-starter/WaqarAudioRightsGate.swift',
    'research/implementation-starter/WaqarLocationDecision.swift',
]:
    check((root/relative).is_file(), f'Missing required asset: {relative}')

for filename in [
    'config/WAQAR_APPROVED_DECISIONS.json',
    'config/WAQAR_NOTIFICATION_COPY_AR.json',
    'research/WAQAR_AUDIO_SOURCE_CATALOG.json',
    '05_DESIGN_TOKENS.json'
]:
    try: json.loads((root/filename).read_text(encoding='utf-8-sig'))
    except Exception as exc: errors.append(f'Invalid JSON at {filename}: {exc}')

try:
    cat = json.loads((root/'research/WAQAR_AUDIO_SOURCE_CATALOG.json').read_text(encoding='utf-8-sig'))
    approved = {'ياسر الدوسري','عمر بن ضياء','هزاع البلوشي','ماهر المعيقلي','عبدالله البعيجان'}
    selected = {entry['owner_name_ar'] for entry in cat['reciters']}
    check(selected == approved, f'Approved reciter list mismatch: {selected}')
    adhan = {entry['name_ar'] for entry in cat['adhan_voices']}
    check(adhan == {'ناصر القطامي', 'ياسر الدوسري'}, 'Approved adhan voices mismatch')
except Exception as exc: errors.append(f'Cannot inspect audio catalog: {exc}')

try:
    data = (root/'14_APPROVED_NOTIFICATIONS_AR.md').read_text(encoding='utf-8-sig')
    check('حان موعد الإقامة، الصلاة الصلاة.' in data, 'Iqama wording not final')
    check('إقامة صلاة {prayer_name}' in data, 'Iqama title not final')
except Exception as exc: errors.append(f'Cannot inspect approved notification copy: {exc}')

media_exts={'.mp3','.m4a','.aac','.caf','.aiff','.wav','.ogg','.flac'}
# Media is reviewed only when config/WAQAR_CONTENT_SOURCES.json pins it by path and SHA-256 (D59).
import hashlib
try: cleared_media=json.loads((root/'config/WAQAR_CONTENT_SOURCES.json').read_text(encoding='utf-8')).get('bundled_files',{})
except Exception: cleared_media={}
shipped_media=[str(p.relative_to(root)) for p in root.rglob('*') if p.is_file() and p.suffix.lower() in media_exts
               and cleared_media.get(p.relative_to(root).as_posix())!=hashlib.sha256(p.read_bytes()).hexdigest()]
check(not shipped_media, f'Unreviewed media detected (only media pinned in the content sources may ship): {shipped_media}')

try:
    with (root/'research/CONTENT_CLEARANCE_TEMPLATE.csv').open(newline='',encoding='utf-8-sig') as f:
        rows=list(csv.DictReader(f))
    check(len(rows)>=7,'Rights worksheet missing rows')
    for row in rows:
        check(row.get('license_status','')!='cleared' or bool(row.get('permission_basis','').strip()),
              f'Rights row marked cleared without permission basis: {row.get("asset_id")}')
except Exception as exc: errors.append(f'Rights worksheet invalid: {exc}')

if errors:
    print('FAIL: WAQAR handoff preflight')
    for msg in errors: print(' -',msg)
    sys.exit(1)
print('PASS: WAQAR owner choices, notification text, core assets, JSON and zero bundled media')
print('NOTE: live API availability, jurisprudential review, sound permissions and iPhone tests remain pending')
