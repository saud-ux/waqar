#!/usr/bin/env python3
"""WAQAR release-configuration check (Phase 08; stdlib only; runs on Windows, macOS and Linux).

Reads configuration only. It never reads, prints or needs a secret value, never signs,
builds or uploads anything, and it does not prove that Apple registrations exist.

Checks, failing with a non-zero exit code on any violation:
  1. Identifiers agree: project.yml, entitlements, WaqarWidgetStorage.appGroup; the widget ID
     is prefixed by the app ID; no Push Notifications entitlement.
  2. Privacy manifests: both parse, declare no tracking, no tracking domains, no collected
     data, only allowed reason codes, and every required-reason API category found in the
     sources each target links (WAQAR code only; the remote Adhan package is not scanned).
  3. project.yml copies both manifests as resources.
  4. Info.plist: location usage strings present, no UIBackgroundModes, no tracking prompt,
     ITSAppUsesNonExemptEncryption = NO (owner decision X9), portrait only with
     UIRequiresFullScreen (owner decision D13).
  5. No credential files tracked or anywhere in Git history; .gitignore covers them.
  6. Workflows contain no archive, export, signing or upload step and reference no secrets,
     except `testflight.yml` (Phase 09): manual dispatch only, `main` only, the `testflight`
     environment, only the four signing secrets, a cleanup step, and still no upload step.

Optional --github: lists repository and `testflight` environment secret NAMES (never values)
and variable names, using GITHUB_TOKEN / GH_TOKEN from the environment or `gh auth token`.
The token is used only in an Authorization header and is never printed.

Usage:  python -X utf8 scripts/check_release_config.py [--github]
"""
from __future__ import annotations

import json
import os
import plistlib
import re
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
STARTER = ROOT / 'progressive/phase-08/WaqarXcodeStarter'
PRESENTATION = ROOT / 'progressive/phase-08/WaqarPresentationCore/Sources'
REPO = 'saud-ux/waqar'
APP_ID = 'com.saudux.waqar'
WIDGET_ID = 'com.saudux.waqar.widgets'
APP_GROUP = 'group.com.saudux.waqar'
TEAM_ID = 'N2KXQ7MVY3'  # Apple Developer Team ID (not a secret)

# Reasons WAQAR may declare (Apple, NSPrivacyAccessedAPITypeReasons):
#   CA92.1 user defaults only the app itself can access; 1C8F.1 user defaults shared in the App Group;
#   C617.1 metadata of files inside the app, App Group or CloudKit container.
ALLOWED_REASONS = {
    'NSPrivacyAccessedAPICategoryUserDefaults': {'CA92.1', '1C8F.1'},
    'NSPrivacyAccessedAPICategoryFileTimestamp': {'C617.1'},
}
REQUIRED_REASONS = {
    'App/PrivacyInfo.xcprivacy': {'NSPrivacyAccessedAPICategoryUserDefaults': {'CA92.1', '1C8F.1'}},
    'Widgets/PrivacyInfo.xcprivacy': {'NSPrivacyAccessedAPICategoryUserDefaults': {'1C8F.1'}},
}
# Source patterns for Apple's required-reason API categories.
API_PATTERNS = {
    'NSPrivacyAccessedAPICategoryUserDefaults': r'\bUserDefaults\b|@AppStorage\b|\bNSUserDefaults\b',
    'NSPrivacyAccessedAPICategoryFileTimestamp': r'attributesOfItem|\bcreationDate\b|\bmodificationDate\b|'
                                                 r'contentModificationDateKey|creationDateKey|getattrlist|\b[fl]?stat\(',
    'NSPrivacyAccessedAPICategorySystemBootTime': r'systemUptime|mach_absolute_time',
    'NSPrivacyAccessedAPICategoryDiskSpace': r'volumeAvailableCapacity|volumeTotalCapacity|systemFreeSize|\bstatfs\(',
    'NSPrivacyAccessedAPICategoryActiveKeyboards': r'activeInputModes',
}
# Swift sources linked into each shipped bundle (tests excluded).
APP_SOURCES = [STARTER / 'App', PRESENTATION] + [ROOT / f'progressive/phase-0{n}/Sources' for n in (2, 3, 4, 5, 6, 7)]
WIDGET_SOURCES = [STARTER / 'Widgets', PRESENTATION]
CREDENTIAL_SUFFIXES = ('.p8', '.p12', '.pfx', '.cer', '.certsigningrequest', '.mobileprovision',
                       '.provisionprofile', '.keychain', '.keychain-db', '.pem', '.key')
FORBIDDEN_STEPS = re.compile(r'xcodebuild\s+archive|-exportArchive|\baltool\b|iTMSTransporter|notarytool|'
                             r'upload-app|fastlane|\bpilot\b|security\s+import|apple-actions/', re.I)
UPLOAD_STEPS = re.compile(r'\baltool\b|iTMSTransporter|notarytool|upload-app|upload-testflight|fastlane|\bpilot\b|'
                          r'apple-actions/', re.I)
SIGNING_WORKFLOW = '.github/workflows/testflight.yml'
DIAGNOSTIC_WORKFLOW = '.github/workflows/signing-diagnostic.yml'
DIAGNOSTIC_SECRETS = {'APPLE_DISTRIBUTION_P12_BASE64', 'APPLE_DISTRIBUTION_P12_PASSWORD'}
SIGNING_SECRETS = {'APPLE_DISTRIBUTION_P12_BASE64', 'APPLE_DISTRIBUTION_P12_PASSWORD',
                   'APP_PROVISIONING_PROFILE_BASE64', 'WIDGET_PROVISIONING_PROFILE_BASE64'}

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


def note(message: str) -> None:
    print('NOTE', message)


def git(*args: str) -> str:
    return subprocess.run(['git', *args], cwd=ROOT, capture_output=True, check=True).stdout.decode('utf-8', 'replace')


def plist(path: Path) -> dict:
    return plistlib.loads(path.read_bytes())


def check_identifiers() -> None:
    spec = (STARTER / 'project.yml').read_text(encoding='utf-8')
    bundle_ids = re.findall(r'PRODUCT_BUNDLE_IDENTIFIER:\s*(\S+)', spec)
    check(APP_ID in bundle_ids and WIDGET_ID in bundle_ids, f'project.yml bundle IDs include {APP_ID} and {WIDGET_ID}')
    check(WIDGET_ID.startswith(APP_ID + '.'), 'widget bundle ID is prefixed by the app bundle ID')
    for rel in ('App/Waqar.entitlements', 'Widgets/WaqarWidgets.entitlements'):
        ent = plist(STARTER / rel)
        check(ent == {'com.apple.security.application-groups': [APP_GROUP]},
              f'{rel}: only the App Group {APP_GROUP} (no Push Notifications, no other capability)')
    models = (PRESENTATION / 'WaqarPresentationCore/WaqarPresentationModels.swift').read_text(encoding='utf-8')
    check(f'appGroup = "{APP_GROUP}"' in models, f'WaqarWidgetStorage.appGroup is {APP_GROUP}')
    for rel in ('App/Info.plist', 'Widgets/Info.plist'):
        check(plist(STARTER / rel).get('CFBundleIdentifier') == '$(PRODUCT_BUNDLE_IDENTIFIER)',
              f'{rel}: CFBundleIdentifier comes from the build setting')


def swift_files(roots: list[Path]) -> list[Path]:
    return [p for r in roots if r.is_dir() for p in r.rglob('*.swift') if '/Tests/' not in p.as_posix()]


def used_categories(roots: list[Path]) -> dict[str, list[str]]:
    used: dict[str, list[str]] = {}
    for path in swift_files(roots):
        text = path.read_text(encoding='utf-8', errors='replace')
        for category, pattern in API_PATTERNS.items():
            if re.search(pattern, text):
                used.setdefault(category, []).append(path.relative_to(ROOT).as_posix())
    return used


def check_privacy_manifests() -> None:
    for rel, roots in (('App/PrivacyInfo.xcprivacy', APP_SOURCES), ('Widgets/PrivacyInfo.xcprivacy', WIDGET_SOURCES)):
        path = STARTER / rel
        if not path.is_file():
            check(False, f'{rel} exists')
            continue
        try:
            manifest = plist(path)
        except Exception as error:  # noqa: BLE001 - report any parse failure
            check(False, f'{rel} parses as a property list ({error})')
            continue
        check(manifest.get('NSPrivacyTracking') is False, f'{rel}: NSPrivacyTracking is false')
        check(manifest.get('NSPrivacyTrackingDomains') == [], f'{rel}: no tracking domains')
        check(manifest.get('NSPrivacyCollectedDataTypes') == [], f'{rel}: no collected data types')
        declared = {e.get('NSPrivacyAccessedAPIType'): set(e.get('NSPrivacyAccessedAPITypeReasons', []))
                    for e in manifest.get('NSPrivacyAccessedAPITypes', [])}
        unknown = {c: sorted(r - ALLOWED_REASONS.get(c, set())) for c, r in declared.items() if r - ALLOWED_REASONS.get(c, set())}
        check(not unknown, f'{rel}: only allowed reason codes' + (f' — not allowed: {unknown}' if unknown else ''))
        missing = {c: sorted(r - declared.get(c, set())) for c, r in REQUIRED_REASONS[rel].items() if r - declared.get(c, set())}
        check(not missing, f'{rel}: required reasons declared' + (f' — missing: {missing}' if missing else ''))
        used = used_categories(roots)
        undeclared = {c: files[:3] for c, files in used.items() if c not in declared}
        check(not undeclared, f'{rel}: every required-reason API category used by its linked WAQAR sources is declared'
              + (f' — undeclared: {undeclared}' if undeclared else ''))
        for category in sorted(set(declared) - set(used)):
            note(f'{rel}: {category} declared but not found in scanned sources (review before release)')
    spec = (STARTER / 'project.yml').read_text(encoding='utf-8')
    for rel in REQUIRED_REASONS:
        folder = rel.split('/')[0]
        listed = re.search(rf'- path: {re.escape(rel)}\n\s+buildPhase: resources', spec)
        excluded = re.search(rf'- path: {folder}\n\s+excludes:\n\s+- PrivacyInfo\.xcprivacy', spec)
        check(bool(listed and excluded), f'project.yml copies {rel} as a resource (once)')


def check_info_plists() -> None:
    info = plist(STARTER / 'App/Info.plist')
    for key in ('NSLocationWhenInUseUsageDescription', 'NSLocationAlwaysAndWhenInUseUsageDescription'):
        check(bool(str(info.get(key, '')).strip()), f'App/Info.plist: {key} present')
    check('UIBackgroundModes' not in info, 'App/Info.plist: no UIBackgroundModes (no continuous background location)')
    check('NSUserTrackingUsageDescription' not in info, 'App/Info.plist: no tracking permission prompt')
    widget = plist(STARTER / 'Widgets/Info.plist')
    check(widget.get('NSExtension', {}).get('NSExtensionPointIdentifier') == 'com.apple.widgetkit-extension',
          'Widgets/Info.plist: WidgetKit extension point')
    check('UIBackgroundModes' not in widget, 'Widgets/Info.plist: no UIBackgroundModes')
    check(info.get('ITSAppUsesNonExemptEncryption') is False,
          'App/Info.plist: ITSAppUsesNonExemptEncryption = NO (owner decision X9, OS-provided TLS only)')
    check(info.get('UISupportedInterfaceOrientations') == ['UIInterfaceOrientationPortrait'],
          'App/Info.plist: portrait only (owner decision D13)')
    check(info.get('UIRequiresFullScreen') is True, 'App/Info.plist: UIRequiresFullScreen (owner decision D13)')


def is_credential(path: str) -> bool:
    name = path.rsplit('/', 1)[-1].lower()
    return name.endswith(CREDENTIAL_SUFFIXES) or name.startswith('authkey_')


def check_credentials() -> None:
    tracked = [p for p in git('ls-files', '-z').split('\0') if p]
    hits = [p for p in tracked if is_credential(p)]
    check(not hits, f'no credential files tracked ({len(tracked)} files)' + (f' — found: {hits}' if hits else ''))
    history = {p for p in git('log', '--all', '--name-only', '--pretty=format:').splitlines() if p}
    hits = sorted(p for p in history if is_credential(p))
    check(not hits, f'no credential files anywhere in Git history ({len(history)} paths)' + (f' — found: {hits}' if hits else ''))
    ignore = (ROOT / '.gitignore').read_text(encoding='utf-8')
    missing = [p for p in ('*.p8', '*.p12', '*.cer', '*.mobileprovision', '*.certSigningRequest', '*.keychain-db')
               if f'\n{p}\n' not in f'\n{ignore}\n']
    check(not missing, '.gitignore covers signing material' + (f' — missing: {missing}' if missing else ''))


def check_signing_workflow(rel: str, text: str) -> None:
    """testflight.yml may sign and export, but only by hand, from main, in the protected environment."""
    trigger = re.search(r'^on:\s*\n((?:[ \t]+.*\n|\s*\n)*)', text + '\n', re.M)
    triggers = re.findall(r'^  (\w+):', trigger.group(1), re.M) if trigger else []
    check(triggers == ['workflow_dispatch'], f'{rel}: manual dispatch only (triggers: {triggers})')
    jobs = re.findall(r'^  (\w[\w-]*):\s*$', text.split('\njobs:', 1)[-1], re.M)
    guards = text.count("if: github.ref == 'refs/heads/main'")
    check(bool(jobs) and guards >= len(jobs), f'{rel}: every job runs from main only ({guards} guards, {len(jobs)} jobs)')
    check(re.search(r'^\s+environment: testflight\s*$', text, re.M) is not None, f'{rel}: signing job uses the testflight environment')
    used = set(re.findall(r'secrets\.(\w+)', text))
    check(bool(used) and used <= SIGNING_SECRETS, f'{rel}: only the signing secrets are used ({sorted(used)})')
    uploads = sorted({m.group(0) for m in UPLOAD_STEPS.finditer(text)})
    check(not uploads, f'{rel}: no upload step (Phase 10 adds it after owner approval)' + (f' — found: {uploads}' if uploads else ''))
    check('security delete-keychain' in text and 'if: always()' in text, f'{rel}: always removes the temporary keychain')
    check(text.count('persist-credentials: false') == text.count('actions/checkout@'), f'{rel}: checkout keeps no credentials')
    check(re.search(r'^permissions:\s*\n\s+contents:\s*read\s*$', text, re.M) is not None,
          f'{rel}: workflow token is read-only by default')


def check_diagnostic_workflow(rel: str, workflow: str) -> None:
    """Allow only manual, main-only, temporary Keychain import; never release or upload."""
    trigger = re.search(r'^on:\s*\n((?:[ \t]+.*\n|\s*\n)*)', workflow + '\n', re.M)
    triggers = re.findall(r'^  (\w+):', trigger.group(1), re.M) if trigger else []
    check(triggers == ['workflow_dispatch'], f'{rel}: manual dispatch only')
    jobs = re.findall(r'^  (\w[\w-]*):\s*    for path in sorted((ROOT / '.github/workflows').glob('*.y*ml')):
        rel = path.relative_to(ROOT).as_posix()
        lines = [line for line in path.read_text(encoding='utf-8').splitlines() if not line.lstrip().startswith('#')]
        text = '\n'.join(lines)
        if rel == SIGNING_WORKFLOW:
            check_signing_workflow(rel, text)
            continue
        if rel == DIAGNOSTIC_WORKFLOW:
            check_diagnostic_workflow(rel, text)
            continue
        steps = sorted({m.group(0) for m in FORBIDDEN_STEPS.finditer(text)})
        check(not steps, f'{rel}: no archive, export, signing or upload step' + (f' — found: {steps}' if steps else ''))
        check('secrets.' not in text, f'{rel}: references no secrets')
        check(re.search(r'^permissions:\s*\n\s+contents:\s*read\s*$', text, re.M) is not None,
              f'{rel}: workflow token is read-only')


def github_token() -> str | None:
    token = os.environ.get('GITHUB_TOKEN') or os.environ.get('GH_TOKEN')
    if token:
        return token
    try:
        out = subprocess.run(['gh', 'auth', 'token'], capture_output=True, text=True, check=True, timeout=20)
        if out.stdout.strip():
            return out.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        pass
    # The credential Git already uses for github.com (e.g. Git Credential Manager); never echoed.
    try:
        out = subprocess.run(['git', 'credential', 'fill'], input='protocol=https\nhost=github.com\n\n',
                             capture_output=True, text=True, check=True, timeout=30,
                             env={**os.environ, 'GIT_TERMINAL_PROMPT': '0'})
        fields = dict(line.split('=', 1) for line in out.stdout.splitlines() if '=' in line)
        return fields.get('password') or None
    except (OSError, subprocess.SubprocessError):
        return None


def api(token: str, path: str) -> dict | None:
    request = urllib.request.Request(f'https://api.github.com/repos/{REPO}{path}', headers={
        'Authorization': f'Bearer {token}', 'Accept': 'application/vnd.github+json', 'X-GitHub-Api-Version': '2022-11-28'})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            note(f'GitHub API {path}: HTTP {error.code}')
            return None
        except urllib.error.URLError as error:
            if attempt == 2:
                note(f'GitHub API {path}: {error.reason}')
    return None


def check_github() -> None:
    token = github_token()
    if not token:
        check(False, 'GitHub token available (set GITHUB_TOKEN or sign in with gh)')
        return
    responses = {key: api(token, path) for key, path in (
        ('secrets', '/actions/secrets?per_page=100'),
        ('env_secrets', '/environments/testflight/secrets?per_page=100'),
        ('variables', '/actions/variables?per_page=100'),
        ('policies', '/environments/testflight/deployment-branch-policies'))}
    unread = [key for key, value in responses.items() if value is None]
    check(not unread, 'GitHub metadata read' + (f' — could not read: {unread} (nothing below is verified for them)' if unread else ''))
    repo_secrets = {s['name'] for s in (responses['secrets'] or {}).get('secrets', [])}
    env_secrets = {s['name'] for s in (responses['env_secrets'] or {}).get('secrets', [])}
    available = repo_secrets | env_secrets
    if responses['secrets'] is not None:
        for name in ('ASC_KEY_ID', 'ASC_ISSUER_ID'):
            check(name in available, f'secret {name} exists (name only)')
        for name in ('ASC_PRIVATE_KEY', 'APPLE_DISTRIBUTION_P12_BASE64', 'APPLE_DISTRIBUTION_P12_PASSWORD',
                     'APP_PROVISIONING_PROFILE_BASE64', 'WIDGET_PROVISIONING_PROFILE_BASE64'):
            where = 'testflight environment' if name in env_secrets else 'repository' if name in repo_secrets else None
            print('INFO' if where else 'PENDING', f'secret {name}: ' + (f'exists ({where})' if where else 'not added yet'))
    if responses['variables'] is not None:
        variables = {v['name']: v.get('value', '') for v in responses['variables'].get('variables', [])}
        check(variables.get('APPLE_TEAM_ID') == TEAM_ID, f'variable APPLE_TEAM_ID is {TEAM_ID}')
        check(variables.get('APP_BUNDLE_ID') == APP_ID, f'variable APP_BUNDLE_ID is {APP_ID}')
        for name, expected in (('WAQAR_WIDGET_BUNDLE_ID', WIDGET_ID), ('WAQAR_APP_GROUP_ID', APP_GROUP)):
            if name in variables:
                check(variables[name] == expected, f'optional variable {name} is {expected}')
            else:
                note(f'optional variable {name} not set (the project uses {expected})')
        leaked = [n for n in variables if re.search(r'KEY|P12|PASSWORD|PROFILE|PRIVATE', n) and n != 'ASC_KEY_ID']
        check(not leaked, 'no credential-like names stored as plain Variables' + (f' — found: {leaked}' if leaked else ''))
    if responses['policies'] is not None:
        names = [p.get('name') for p in responses['policies'].get('branch_policies', [])]
        check(names == ['main'], 'testflight environment deploys from main only')


def main() -> int:
    check_identifiers()
    check_privacy_manifests()
    check_info_plists()
    check_credentials()
    check_workflows()
    if '--github' in sys.argv[1:]:
        check_github()
    print(f'RESULT: {passes}/{passes + len(failures)} checks passed')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
, workflow.split('\njobs:', 1)[-1], re.M)
    check(jobs == ['diagnose'] and workflow.count("if: github.ref == 'refs/heads/main'") == 1,
          f'{rel}: one main-only diagnostic job')
    check(re.search(r'^\s+environment: testflight\s*    for path in sorted((ROOT / '.github/workflows').glob('*.y*ml')):
        rel = path.relative_to(ROOT).as_posix()
        lines = [line for line in path.read_text(encoding='utf-8').splitlines() if not line.lstrip().startswith('#')]
        text = '\n'.join(lines)
        if rel == SIGNING_WORKFLOW:
            check_signing_workflow(rel, text)
            continue
        steps = sorted({m.group(0) for m in FORBIDDEN_STEPS.finditer(text)})
        check(not steps, f'{rel}: no archive, export, signing or upload step' + (f' — found: {steps}' if steps else ''))
        check('secrets.' not in text, f'{rel}: references no secrets')
        check(re.search(r'^permissions:\s*\n\s+contents:\s*read\s*$', text, re.M) is not None,
              f'{rel}: workflow token is read-only')


def github_token() -> str | None:
    token = os.environ.get('GITHUB_TOKEN') or os.environ.get('GH_TOKEN')
    if token:
        return token
    try:
        out = subprocess.run(['gh', 'auth', 'token'], capture_output=True, text=True, check=True, timeout=20)
        if out.stdout.strip():
            return out.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        pass
    # The credential Git already uses for github.com (e.g. Git Credential Manager); never echoed.
    try:
        out = subprocess.run(['git', 'credential', 'fill'], input='protocol=https\nhost=github.com\n\n',
                             capture_output=True, text=True, check=True, timeout=30,
                             env={**os.environ, 'GIT_TERMINAL_PROMPT': '0'})
        fields = dict(line.split('=', 1) for line in out.stdout.splitlines() if '=' in line)
        return fields.get('password') or None
    except (OSError, subprocess.SubprocessError):
        return None


def api(token: str, path: str) -> dict | None:
    request = urllib.request.Request(f'https://api.github.com/repos/{REPO}{path}', headers={
        'Authorization': f'Bearer {token}', 'Accept': 'application/vnd.github+json', 'X-GitHub-Api-Version': '2022-11-28'})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            note(f'GitHub API {path}: HTTP {error.code}')
            return None
        except urllib.error.URLError as error:
            if attempt == 2:
                note(f'GitHub API {path}: {error.reason}')
    return None


def check_github() -> None:
    token = github_token()
    if not token:
        check(False, 'GitHub token available (set GITHUB_TOKEN or sign in with gh)')
        return
    responses = {key: api(token, path) for key, path in (
        ('secrets', '/actions/secrets?per_page=100'),
        ('env_secrets', '/environments/testflight/secrets?per_page=100'),
        ('variables', '/actions/variables?per_page=100'),
        ('policies', '/environments/testflight/deployment-branch-policies'))}
    unread = [key for key, value in responses.items() if value is None]
    check(not unread, 'GitHub metadata read' + (f' — could not read: {unread} (nothing below is verified for them)' if unread else ''))
    repo_secrets = {s['name'] for s in (responses['secrets'] or {}).get('secrets', [])}
    env_secrets = {s['name'] for s in (responses['env_secrets'] or {}).get('secrets', [])}
    available = repo_secrets | env_secrets
    if responses['secrets'] is not None:
        for name in ('ASC_KEY_ID', 'ASC_ISSUER_ID'):
            check(name in available, f'secret {name} exists (name only)')
        for name in ('ASC_PRIVATE_KEY', 'APPLE_DISTRIBUTION_P12_BASE64', 'APPLE_DISTRIBUTION_P12_PASSWORD',
                     'APP_PROVISIONING_PROFILE_BASE64', 'WIDGET_PROVISIONING_PROFILE_BASE64'):
            where = 'testflight environment' if name in env_secrets else 'repository' if name in repo_secrets else None
            print('INFO' if where else 'PENDING', f'secret {name}: ' + (f'exists ({where})' if where else 'not added yet'))
    if responses['variables'] is not None:
        variables = {v['name']: v.get('value', '') for v in responses['variables'].get('variables', [])}
        check(variables.get('APPLE_TEAM_ID') == TEAM_ID, f'variable APPLE_TEAM_ID is {TEAM_ID}')
        check(variables.get('APP_BUNDLE_ID') == APP_ID, f'variable APP_BUNDLE_ID is {APP_ID}')
        for name, expected in (('WAQAR_WIDGET_BUNDLE_ID', WIDGET_ID), ('WAQAR_APP_GROUP_ID', APP_GROUP)):
            if name in variables:
                check(variables[name] == expected, f'optional variable {name} is {expected}')
            else:
                note(f'optional variable {name} not set (the project uses {expected})')
        leaked = [n for n in variables if re.search(r'KEY|P12|PASSWORD|PROFILE|PRIVATE', n) and n != 'ASC_KEY_ID']
        check(not leaked, 'no credential-like names stored as plain Variables' + (f' — found: {leaked}' if leaked else ''))
    if responses['policies'] is not None:
        names = [p.get('name') for p in responses['policies'].get('branch_policies', [])]
        check(names == ['main'], 'testflight environment deploys from main only')


def main() -> int:
    check_identifiers()
    check_privacy_manifests()
    check_info_plists()
    check_credentials()
    check_workflows()
    if '--github' in sys.argv[1:]:
        check_github()
    print(f'RESULT: {passes}/{passes + len(failures)} checks passed')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
, workflow, re.M) is not None,
          f'{rel}: uses the existing protected testflight environment')
    check(re.search(r'^\s+runs-on: macos-26\s*    for path in sorted((ROOT / '.github/workflows').glob('*.y*ml')):
        rel = path.relative_to(ROOT).as_posix()
        lines = [line for line in path.read_text(encoding='utf-8').splitlines() if not line.lstrip().startswith('#')]
        text = '\n'.join(lines)
        if rel == SIGNING_WORKFLOW:
            check_signing_workflow(rel, text)
            continue
        steps = sorted({m.group(0) for m in FORBIDDEN_STEPS.finditer(text)})
        check(not steps, f'{rel}: no archive, export, signing or upload step' + (f' — found: {steps}' if steps else ''))
        check('secrets.' not in text, f'{rel}: references no secrets')
        check(re.search(r'^permissions:\s*\n\s+contents:\s*read\s*$', text, re.M) is not None,
              f'{rel}: workflow token is read-only')


def github_token() -> str | None:
    token = os.environ.get('GITHUB_TOKEN') or os.environ.get('GH_TOKEN')
    if token:
        return token
    try:
        out = subprocess.run(['gh', 'auth', 'token'], capture_output=True, text=True, check=True, timeout=20)
        if out.stdout.strip():
            return out.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        pass
    # The credential Git already uses for github.com (e.g. Git Credential Manager); never echoed.
    try:
        out = subprocess.run(['git', 'credential', 'fill'], input='protocol=https\nhost=github.com\n\n',
                             capture_output=True, text=True, check=True, timeout=30,
                             env={**os.environ, 'GIT_TERMINAL_PROMPT': '0'})
        fields = dict(line.split('=', 1) for line in out.stdout.splitlines() if '=' in line)
        return fields.get('password') or None
    except (OSError, subprocess.SubprocessError):
        return None


def api(token: str, path: str) -> dict | None:
    request = urllib.request.Request(f'https://api.github.com/repos/{REPO}{path}', headers={
        'Authorization': f'Bearer {token}', 'Accept': 'application/vnd.github+json', 'X-GitHub-Api-Version': '2022-11-28'})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            note(f'GitHub API {path}: HTTP {error.code}')
            return None
        except urllib.error.URLError as error:
            if attempt == 2:
                note(f'GitHub API {path}: {error.reason}')
    return None


def check_github() -> None:
    token = github_token()
    if not token:
        check(False, 'GitHub token available (set GITHUB_TOKEN or sign in with gh)')
        return
    responses = {key: api(token, path) for key, path in (
        ('secrets', '/actions/secrets?per_page=100'),
        ('env_secrets', '/environments/testflight/secrets?per_page=100'),
        ('variables', '/actions/variables?per_page=100'),
        ('policies', '/environments/testflight/deployment-branch-policies'))}
    unread = [key for key, value in responses.items() if value is None]
    check(not unread, 'GitHub metadata read' + (f' — could not read: {unread} (nothing below is verified for them)' if unread else ''))
    repo_secrets = {s['name'] for s in (responses['secrets'] or {}).get('secrets', [])}
    env_secrets = {s['name'] for s in (responses['env_secrets'] or {}).get('secrets', [])}
    available = repo_secrets | env_secrets
    if responses['secrets'] is not None:
        for name in ('ASC_KEY_ID', 'ASC_ISSUER_ID'):
            check(name in available, f'secret {name} exists (name only)')
        for name in ('ASC_PRIVATE_KEY', 'APPLE_DISTRIBUTION_P12_BASE64', 'APPLE_DISTRIBUTION_P12_PASSWORD',
                     'APP_PROVISIONING_PROFILE_BASE64', 'WIDGET_PROVISIONING_PROFILE_BASE64'):
            where = 'testflight environment' if name in env_secrets else 'repository' if name in repo_secrets else None
            print('INFO' if where else 'PENDING', f'secret {name}: ' + (f'exists ({where})' if where else 'not added yet'))
    if responses['variables'] is not None:
        variables = {v['name']: v.get('value', '') for v in responses['variables'].get('variables', [])}
        check(variables.get('APPLE_TEAM_ID') == TEAM_ID, f'variable APPLE_TEAM_ID is {TEAM_ID}')
        check(variables.get('APP_BUNDLE_ID') == APP_ID, f'variable APP_BUNDLE_ID is {APP_ID}')
        for name, expected in (('WAQAR_WIDGET_BUNDLE_ID', WIDGET_ID), ('WAQAR_APP_GROUP_ID', APP_GROUP)):
            if name in variables:
                check(variables[name] == expected, f'optional variable {name} is {expected}')
            else:
                note(f'optional variable {name} not set (the project uses {expected})')
        leaked = [n for n in variables if re.search(r'KEY|P12|PASSWORD|PROFILE|PRIVATE', n) and n != 'ASC_KEY_ID']
        check(not leaked, 'no credential-like names stored as plain Variables' + (f' — found: {leaked}' if leaked else ''))
    if responses['policies'] is not None:
        names = [p.get('name') for p in responses['policies'].get('branch_policies', [])]
        check(names == ['main'], 'testflight environment deploys from main only')


def main() -> int:
    check_identifiers()
    check_privacy_manifests()
    check_info_plists()
    check_credentials()
    check_workflows()
    if '--github' in sys.argv[1:]:
        check_github()
    print(f'RESULT: {passes}/{passes + len(failures)} checks passed')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
, workflow, re.M) is not None,
          f'{rel}: checks real Keychain import on macOS')
    used = set(re.findall(r'secrets\.(\w+)', workflow))
    check(used == DIAGNOSTIC_SECRETS, f'{rel}: only two certificate secrets read')
    check('trap cleanup EXIT' in workflow and 'security delete-keychain' in workflow
          and 'rm -rf "$tmp"' in workflow, f'{rel}: temporary files and Keychain always cleaned')
    check('openssl pkcs12' in workflow and 'security import' in workflow and 'security find-identity' in workflow,
          f'{rel}: verifies PKCS12 and actual Keychain import')
    prohibited = re.compile(r'\bxcodebuild\b|\bcurl\b|\bwget\b|\bgit\s+push\b|'
                            r'actions/(?:upload-artifact|checkout)@|\biTMSTransporter\b|'
                            r'\baltool\b|\bfastlane\b|https?://|\bssh\b', re.I)
    check(not prohibited.search(workflow) and not UPLOAD_STEPS.search(workflow),
          f'{rel}: no network, checkout, artifacts, archive, export or upload')
    check(re.search(r'^permissions:\s*\n\s+contents:\s*read\s*    for path in sorted((ROOT / '.github/workflows').glob('*.y*ml')):
        rel = path.relative_to(ROOT).as_posix()
        lines = [line for line in path.read_text(encoding='utf-8').splitlines() if not line.lstrip().startswith('#')]
        text = '\n'.join(lines)
        if rel == SIGNING_WORKFLOW:
            check_signing_workflow(rel, text)
            continue
        steps = sorted({m.group(0) for m in FORBIDDEN_STEPS.finditer(text)})
        check(not steps, f'{rel}: no archive, export, signing or upload step' + (f' — found: {steps}' if steps else ''))
        check('secrets.' not in text, f'{rel}: references no secrets')
        check(re.search(r'^permissions:\s*\n\s+contents:\s*read\s*$', text, re.M) is not None,
              f'{rel}: workflow token is read-only')


def github_token() -> str | None:
    token = os.environ.get('GITHUB_TOKEN') or os.environ.get('GH_TOKEN')
    if token:
        return token
    try:
        out = subprocess.run(['gh', 'auth', 'token'], capture_output=True, text=True, check=True, timeout=20)
        if out.stdout.strip():
            return out.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        pass
    # The credential Git already uses for github.com (e.g. Git Credential Manager); never echoed.
    try:
        out = subprocess.run(['git', 'credential', 'fill'], input='protocol=https\nhost=github.com\n\n',
                             capture_output=True, text=True, check=True, timeout=30,
                             env={**os.environ, 'GIT_TERMINAL_PROMPT': '0'})
        fields = dict(line.split('=', 1) for line in out.stdout.splitlines() if '=' in line)
        return fields.get('password') or None
    except (OSError, subprocess.SubprocessError):
        return None


def api(token: str, path: str) -> dict | None:
    request = urllib.request.Request(f'https://api.github.com/repos/{REPO}{path}', headers={
        'Authorization': f'Bearer {token}', 'Accept': 'application/vnd.github+json', 'X-GitHub-Api-Version': '2022-11-28'})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            note(f'GitHub API {path}: HTTP {error.code}')
            return None
        except urllib.error.URLError as error:
            if attempt == 2:
                note(f'GitHub API {path}: {error.reason}')
    return None


def check_github() -> None:
    token = github_token()
    if not token:
        check(False, 'GitHub token available (set GITHUB_TOKEN or sign in with gh)')
        return
    responses = {key: api(token, path) for key, path in (
        ('secrets', '/actions/secrets?per_page=100'),
        ('env_secrets', '/environments/testflight/secrets?per_page=100'),
        ('variables', '/actions/variables?per_page=100'),
        ('policies', '/environments/testflight/deployment-branch-policies'))}
    unread = [key for key, value in responses.items() if value is None]
    check(not unread, 'GitHub metadata read' + (f' — could not read: {unread} (nothing below is verified for them)' if unread else ''))
    repo_secrets = {s['name'] for s in (responses['secrets'] or {}).get('secrets', [])}
    env_secrets = {s['name'] for s in (responses['env_secrets'] or {}).get('secrets', [])}
    available = repo_secrets | env_secrets
    if responses['secrets'] is not None:
        for name in ('ASC_KEY_ID', 'ASC_ISSUER_ID'):
            check(name in available, f'secret {name} exists (name only)')
        for name in ('ASC_PRIVATE_KEY', 'APPLE_DISTRIBUTION_P12_BASE64', 'APPLE_DISTRIBUTION_P12_PASSWORD',
                     'APP_PROVISIONING_PROFILE_BASE64', 'WIDGET_PROVISIONING_PROFILE_BASE64'):
            where = 'testflight environment' if name in env_secrets else 'repository' if name in repo_secrets else None
            print('INFO' if where else 'PENDING', f'secret {name}: ' + (f'exists ({where})' if where else 'not added yet'))
    if responses['variables'] is not None:
        variables = {v['name']: v.get('value', '') for v in responses['variables'].get('variables', [])}
        check(variables.get('APPLE_TEAM_ID') == TEAM_ID, f'variable APPLE_TEAM_ID is {TEAM_ID}')
        check(variables.get('APP_BUNDLE_ID') == APP_ID, f'variable APP_BUNDLE_ID is {APP_ID}')
        for name, expected in (('WAQAR_WIDGET_BUNDLE_ID', WIDGET_ID), ('WAQAR_APP_GROUP_ID', APP_GROUP)):
            if name in variables:
                check(variables[name] == expected, f'optional variable {name} is {expected}')
            else:
                note(f'optional variable {name} not set (the project uses {expected})')
        leaked = [n for n in variables if re.search(r'KEY|P12|PASSWORD|PROFILE|PRIVATE', n) and n != 'ASC_KEY_ID']
        check(not leaked, 'no credential-like names stored as plain Variables' + (f' — found: {leaked}' if leaked else ''))
    if responses['policies'] is not None:
        names = [p.get('name') for p in responses['policies'].get('branch_policies', [])]
        check(names == ['main'], 'testflight environment deploys from main only')


def main() -> int:
    check_identifiers()
    check_privacy_manifests()
    check_info_plists()
    check_credentials()
    check_workflows()
    if '--github' in sys.argv[1:]:
        check_github()
    print(f'RESULT: {passes}/{passes + len(failures)} checks passed')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
, workflow, re.M) is not None,
          f'{rel}: read-only workflow token')


def check_workflows() -> None:
    for path in sorted((ROOT / '.github/workflows').glob('*.y*ml')):
        rel = path.relative_to(ROOT).as_posix()
        lines = [line for line in path.read_text(encoding='utf-8').splitlines() if not line.lstrip().startswith('#')]
        text = '\n'.join(lines)
        if rel == SIGNING_WORKFLOW:
            check_signing_workflow(rel, text)
            continue
        steps = sorted({m.group(0) for m in FORBIDDEN_STEPS.finditer(text)})
        check(not steps, f'{rel}: no archive, export, signing or upload step' + (f' — found: {steps}' if steps else ''))
        check('secrets.' not in text, f'{rel}: references no secrets')
        check(re.search(r'^permissions:\s*\n\s+contents:\s*read\s*$', text, re.M) is not None,
              f'{rel}: workflow token is read-only')


def github_token() -> str | None:
    token = os.environ.get('GITHUB_TOKEN') or os.environ.get('GH_TOKEN')
    if token:
        return token
    try:
        out = subprocess.run(['gh', 'auth', 'token'], capture_output=True, text=True, check=True, timeout=20)
        if out.stdout.strip():
            return out.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        pass
    # The credential Git already uses for github.com (e.g. Git Credential Manager); never echoed.
    try:
        out = subprocess.run(['git', 'credential', 'fill'], input='protocol=https\nhost=github.com\n\n',
                             capture_output=True, text=True, check=True, timeout=30,
                             env={**os.environ, 'GIT_TERMINAL_PROMPT': '0'})
        fields = dict(line.split('=', 1) for line in out.stdout.splitlines() if '=' in line)
        return fields.get('password') or None
    except (OSError, subprocess.SubprocessError):
        return None


def api(token: str, path: str) -> dict | None:
    request = urllib.request.Request(f'https://api.github.com/repos/{REPO}{path}', headers={
        'Authorization': f'Bearer {token}', 'Accept': 'application/vnd.github+json', 'X-GitHub-Api-Version': '2022-11-28'})
    for attempt in range(3):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            note(f'GitHub API {path}: HTTP {error.code}')
            return None
        except urllib.error.URLError as error:
            if attempt == 2:
                note(f'GitHub API {path}: {error.reason}')
    return None


def check_github() -> None:
    token = github_token()
    if not token:
        check(False, 'GitHub token available (set GITHUB_TOKEN or sign in with gh)')
        return
    responses = {key: api(token, path) for key, path in (
        ('secrets', '/actions/secrets?per_page=100'),
        ('env_secrets', '/environments/testflight/secrets?per_page=100'),
        ('variables', '/actions/variables?per_page=100'),
        ('policies', '/environments/testflight/deployment-branch-policies'))}
    unread = [key for key, value in responses.items() if value is None]
    check(not unread, 'GitHub metadata read' + (f' — could not read: {unread} (nothing below is verified for them)' if unread else ''))
    repo_secrets = {s['name'] for s in (responses['secrets'] or {}).get('secrets', [])}
    env_secrets = {s['name'] for s in (responses['env_secrets'] or {}).get('secrets', [])}
    available = repo_secrets | env_secrets
    if responses['secrets'] is not None:
        for name in ('ASC_KEY_ID', 'ASC_ISSUER_ID'):
            check(name in available, f'secret {name} exists (name only)')
        for name in ('ASC_PRIVATE_KEY', 'APPLE_DISTRIBUTION_P12_BASE64', 'APPLE_DISTRIBUTION_P12_PASSWORD',
                     'APP_PROVISIONING_PROFILE_BASE64', 'WIDGET_PROVISIONING_PROFILE_BASE64'):
            where = 'testflight environment' if name in env_secrets else 'repository' if name in repo_secrets else None
            print('INFO' if where else 'PENDING', f'secret {name}: ' + (f'exists ({where})' if where else 'not added yet'))
    if responses['variables'] is not None:
        variables = {v['name']: v.get('value', '') for v in responses['variables'].get('variables', [])}
        check(variables.get('APPLE_TEAM_ID') == TEAM_ID, f'variable APPLE_TEAM_ID is {TEAM_ID}')
        check(variables.get('APP_BUNDLE_ID') == APP_ID, f'variable APP_BUNDLE_ID is {APP_ID}')
        for name, expected in (('WAQAR_WIDGET_BUNDLE_ID', WIDGET_ID), ('WAQAR_APP_GROUP_ID', APP_GROUP)):
            if name in variables:
                check(variables[name] == expected, f'optional variable {name} is {expected}')
            else:
                note(f'optional variable {name} not set (the project uses {expected})')
        leaked = [n for n in variables if re.search(r'KEY|P12|PASSWORD|PROFILE|PRIVATE', n) and n != 'ASC_KEY_ID']
        check(not leaked, 'no credential-like names stored as plain Variables' + (f' — found: {leaked}' if leaked else ''))
    if responses['policies'] is not None:
        names = [p.get('name') for p in responses['policies'].get('branch_policies', [])]
        check(names == ['main'], 'testflight environment deploys from main only')


def main() -> int:
    check_identifiers()
    check_privacy_manifests()
    check_info_plists()
    check_credentials()
    check_workflows()
    if '--github' in sys.argv[1:]:
        check_github()
    print(f'RESULT: {passes}/{passes + len(failures)} checks passed')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
