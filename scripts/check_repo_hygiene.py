#!/usr/bin/env python3
"""WAQAR repository hygiene gate (stdlib only; runs on Windows, macOS and Linux).

Checks, failing with a non-zero exit code on any violation:
  1. Protected approved assets match docs/ASSET_BASELINE_SHA256.json, in the
     working tree AND in the git index (what will actually be committed).
  2. All 10 approved notification templates (config JSON) appear verbatim in the
     CSV copy and in the Swift notification planner; forbidden iqama wording absent.
  3. No tracked secrets / signing material / forbidden file types / oversized files.
  4. No placeholder identifiers; app, widget and App Group IDs match the approved values.

Usage:  python -X utf8 scripts/check_repo_hygiene.py
"""
from __future__ import annotations

import csv
import hashlib
import io
import json
import plistlib
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MAX_BYTES = 5 * 1024 * 1024
FORBIDDEN_SUFFIXES = ('.p8', '.p12', '.pfx', '.cer', '.mobileprovision', '.provisionprofile',
                      '.keychain', '.keychain-db', '.ipa', '.xcarchive', '.zip', '.sqlite', '.sqlite3', '.env')
# Built from fragments so this file never matches its own patterns.
SECRET_PATTERNS = [re.compile(p) for p in (
    '-----BEGIN ' + r'(?:EC |RSA |OPENSSH |ENCRYPTED )?PRIVATE KEY-----',
    'gh' + r'[pousr]_[A-Za-z0-9]{30,}',
    'github' + r'_pat_[A-Za-z0-9_]{40,}',
    # Not in the middle of a long base64 run: a font embedded in a page has these letters by chance (2026-12-28).
    r'(?<![A-Za-z0-9+/]{20})' + 'AK' + r'IA[0-9A-Z]{16}(?![0-9A-Z])',
    r'(?i)(?:p12|certificate|keychain)_?password\s*[:=]\s*["\'][^"\'\s]{6,}',
)]
PLACEHOLDERS = ('com.example', "DEVELOPMENT_TEAM: ''")
APP_ID = 'com.saudux.waqar'
WIDGET_ID = 'com.saudux.waqar.widgets'
APP_GROUP = 'group.com.saudux.waqar'

failures: list[str] = []
passes = 0


def check(ok: bool, message: str) -> None:
    global passes
    if ok:
        passes += 1
        print('PASS', message)
    else:
        failures.append(message)
        print('FAIL', message)


def git(*args: str) -> bytes:
    return subprocess.run(['git', *args], cwd=ROOT, capture_output=True, check=True).stdout


def tracked_files() -> list[str]:
    return [p for p in git('ls-files', '-z').decode('utf-8').split('\0') if p]


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def check_assets() -> None:
    baseline = json.loads((ROOT / 'docs/ASSET_BASELINE_SHA256.json').read_text(encoding='utf-8'))['assets']
    disk_bad = [p for p, h in baseline.items() if not (ROOT / p).is_file() or sha256((ROOT / p).read_bytes()) != h]
    check(not disk_bad, f'{len(baseline)} protected assets match baseline on disk' + (f' — differ: {disk_bad}' if disk_bad else ''))
    index_bad = []
    for p, h in baseline.items():
        blob = subprocess.run(['git', 'show', ':' + p], cwd=ROOT, capture_output=True).stdout
        if sha256(blob) != h:
            index_bad.append(p)
    check(not index_bad, f'{len(baseline)} protected assets match baseline in git index' + (f' — differ: {index_bad}' if index_bad else ''))


def swift_literals(source: str) -> list[str]:
    """String literals with each \\( ... ) interpolation collapsed to a NUL placeholder."""
    out, i = [], 0
    while i < len(source):
        if source[i] == '"':
            i, buf = i + 1, []
            while source[i] != '"':
                if source[i] == '\\' and source[i + 1] == '(':
                    depth, i = 1, i + 2
                    while depth:
                        depth += {'(': 1, ')': -1}.get(source[i], 0)
                        i += 1
                    buf.append('\0')
                else:
                    buf.append(source[i])
                    i += 1
            out.append(''.join(buf))
        i += 1
    return out


def check_notifications() -> None:
    config = json.loads((ROOT / 'config/WAQAR_NOTIFICATION_COPY_AR.json').read_text(encoding='utf-8'))['notifications']
    check(len(config) == 10, 'config defines exactly 10 notification templates')
    rows = list(csv.DictReader(io.StringIO((ROOT / 'notifications/WAQAR_NOTIFICATION_COPY_AR.csv').read_text(encoding='utf-8-sig'))))
    by_id = {r['id']: r for r in rows}
    csv_ok = all(by_id.get(n['id'], {}).get('العنوان') == n['title'] and by_id.get(n['id'], {}).get('النص') == n['body'] for n in config)
    check(csv_ok and len(rows) == 10, 'notification CSV matches config title/body for all 10 ids')
    planner = (ROOT / 'progressive/phase-07/Sources/WaqarPrayerCore/NotificationPlan.swift').read_text(encoding='utf-8')
    # D215: a template is `tr("… {} …", value)`, so `{}` marks a value like an interpolation does.
    literals = {text.replace('{}', '\0') for text in swift_literals(planner)}
    missing = [f"{n['id']}.{f}" for n in config for f in ('title', 'body')
               if re.sub(r'\{[a-z_]+\}', '\0', n[f]) not in literals]
    check(not missing, '20/20 approved title/body templates verbatim in Swift planner' + (f' — missing: {missing}' if missing else ''))
    check(not any(w in planner for w in ('حسب إعداداتك', 'وفق إعداداتك')), 'forbidden iqama wording absent from planner')


def content_manifest() -> dict:
    path = ROOT / 'config/WAQAR_CONTENT_SOURCES.json'
    return json.loads(path.read_text(encoding='utf-8')) if path.exists() else {'bundled_files': {}}


def check_bundled_content() -> None:
    """Owner-approved bundled content must match its pinned checksum; the Quran DB must carry the
    approved provenance and the canonical counts, and come from the pinned official source file."""
    manifest = content_manifest()
    pinned = manifest.get('bundled_files', {})
    bad = [p for p, h in pinned.items() if not (ROOT / p).is_file() or sha256((ROOT / p).read_bytes()) != h]
    check(not bad, f'{len(pinned)} bundled content files match config/WAQAR_CONTENT_SOURCES.json' + (f' — differ: {bad}' if bad else ''))
    db_paths = [p for p in pinned if p.endswith('.sqlite')]
    if not db_paths:
        return
    import sqlite3
    source = next(s for s in manifest['sources'] if s['id'] == 'quran_text_hafs_kfgqpc_v15')
    con = sqlite3.connect(f'file:{ROOT / db_paths[0]}?mode=ro', uri=True)
    try:
        counts = con.execute('SELECT COUNT(*), COUNT(DISTINCT sura), COUNT(DISTINCT page), COUNT(DISTINCT juz) FROM verse').fetchone()
        prov = dict(con.execute('SELECT key, value FROM provenance').fetchall())
        integrity = con.execute('PRAGMA integrity_check').fetchone()[0]
    finally:
        con.close()
    check(counts == (6236, 114, 604, 30) and integrity == 'ok', f'bundled Quran DB: {counts}, integrity {integrity}')
    check(prov.get('state') == 'VERIFIED_IMPORT_RIGHTS_REVIEWED'
          and prov.get('source_file_sha256') == source['imported_member_sha256']
          and prov.get('source_container_sha256') == source['archive_sha256'],
          'bundled Quran DB provenance: approved state and official source checksums')


def check_tracked_content(files: list[str]) -> None:
    allowed = set(content_manifest().get('bundled_files', {}))
    bad_types = [p for p in files if (p.lower().endswith(FORBIDDEN_SUFFIXES) and p not in allowed) or Path(p).name.startswith('.env')]
    check(not bad_types, 'no signing material / archives / databases / .env tracked' + (f' — found: {bad_types}' if bad_types else ''))
    large = [p for p in files if (ROOT / p).is_file() and (ROOT / p).stat().st_size > MAX_BYTES]
    check(not large, f'no tracked file larger than {MAX_BYTES // (1024 * 1024)} MB' + (f' — found: {large}' if large else ''))
    hits = []
    for p in files:
        path = ROOT / p
        if not path.is_file():
            continue
        text = path.read_bytes().decode('utf-8', errors='ignore')
        hits += [f'{p} ({pat.pattern[:18]}…)' for pat in SECRET_PATTERNS if pat.search(text)]
    check(not hits, f'secret-pattern scan clean across {len(files)} tracked files' + (f' — hits: {hits}' if hits else ''))


def check_placeholders(files: list[str]) -> None:
    found = []
    for p in files:
        if p.endswith(('.swift', '.yml', '.plist', '.entitlements')) and (ROOT / p).is_file():
            for n, line in enumerate((ROOT / p).read_text(encoding='utf-8', errors='replace').splitlines(), 1):
                if any(ph in line for ph in PLACEHOLDERS):
                    found.append(f'{p}:{n}: {line.strip()}')
    check(not found, 'no placeholder identifiers in Swift/project/plist/entitlements files' + (f' — found: {found}' if found else ''))


def check_identifiers() -> None:
    starter = ROOT / 'progressive/phase-08/WaqarXcodeStarter'
    spec = (starter / 'project.yml').read_text(encoding='utf-8')
    check(f'PRODUCT_BUNDLE_IDENTIFIER: {APP_ID}\n' in spec and f'PRODUCT_BUNDLE_IDENTIFIER: {WIDGET_ID}\n' in spec,
          f'project.yml uses {APP_ID} and {WIDGET_ID}')
    groups = []
    for rel in ('App/Waqar.entitlements', 'Widgets/WaqarWidgets.entitlements'):
        groups.append(plistlib.loads((starter / rel).read_bytes()).get('com.apple.security.application-groups'))
    models = (ROOT / 'progressive/phase-08/WaqarPresentationCore/Sources/WaqarPresentationCore/WaqarPresentationModels.swift').read_text(encoding='utf-8')
    check(groups == [[APP_GROUP], [APP_GROUP]] and f'appGroup = "{APP_GROUP}"' in models,
          f'app + widget entitlements and WaqarWidgetStorage.appGroup all use {APP_GROUP}')


def main() -> int:
    files = tracked_files()
    check_assets()
    check_notifications()
    check_tracked_content(files)
    check_bundled_content()
    check_placeholders(files)
    check_identifiers()
    print(f'RESULT: {passes}/{passes + len(failures)} checks passed')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
