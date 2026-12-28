#!/usr/bin/env python3
"""Check a downloaded WAQAR App Store provisioning profile offline (Phase 08; stdlib only).

Run it on the .mobileprovision files you downloaded, kept OUTSIDE the repository and outside
Dropbox. It reads the profile's embedded property list (a profile holds no private key) and prints
only non-secret fields: name, App ID, team, App Group, expiry, device list and the SHA-1
fingerprints of the certificates it trusts. It never uploads, copies or base64-encodes anything.

It checks the profile is a distribution profile (no devices, no debugging) for the expected App ID,
with the App Group; the app's profile carries production Push Notifications for the reply
notification (D184), the widget's carries none. Compare the fingerprint with your certificate:
    openssl x509 -inform DER -in distribution.cer -noout -fingerprint -sha1

Usage:  python -X utf8 scripts/inspect_provisioning_profile.py app|widget PATH_TO.mobileprovision [--ad-hoc]
"""
from __future__ import annotations

import datetime
import hashlib
import plistlib
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TEAM_ID = 'N2KXQ7MVY3'
APP_GROUP = 'group.com.saudux.waqar'
EXPECTED = {'app': 'com.saudux.waqar', 'widget': 'com.saudux.waqar.widgets'}

failures: list[str] = []


def check(ok: bool, message: str) -> None:
    print('PASS' if ok else 'FAIL', message)
    if not ok:
        failures.append(message)


def embedded_plist(data: bytes) -> dict:
    start, end = data.find(b'<?xml'), data.find(b'</plist>')
    if start < 0 or end < 0:
        raise ValueError('no property list found: is this a .mobileprovision file?')
    return plistlib.loads(data[start:end + len(b'</plist>')])


def main() -> int:
    ad_hoc = '--ad-hoc' in sys.argv
    if ad_hoc:
        sys.argv.remove('--ad-hoc')
    if len(sys.argv) != 3 or sys.argv[1] not in EXPECTED:
        print(__doc__)
        return 2
    kind, path = sys.argv[1], Path(sys.argv[2]).resolve()
    if ROOT in path.parents or 'dropbox' in path.as_posix().lower():
        print('WARN this file is inside the repository or a Dropbox folder; move it to a private folder outside both.')
    profile = embedded_plist(path.read_bytes())
    entitlements = profile.get('Entitlements', {})
    bundle_id = EXPECTED[kind]
    expires = profile.get('ExpirationDate')
    now = datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)
    print(f'name: {profile.get("Name")}')
    print(f'app ID name: {profile.get("AppIDName")}')
    print(f'expires: {expires:%Y-%m-%d}' if expires else 'expires: unknown')
    for cert in profile.get('DeveloperCertificates', []):
        print('certificate SHA-1:', ':'.join(f'{b:02X}' for b in hashlib.sha1(cert).digest()))
    check(profile.get('TeamIdentifier') == [TEAM_ID], f'team {TEAM_ID}')
    check(entitlements.get('application-identifier') == f'{TEAM_ID}.{bundle_id}', f'App ID {bundle_id}')
    check(entitlements.get('com.apple.security.application-groups') == [APP_GROUP], f'App Group {APP_GROUP}')
    if kind == 'app':
        check(entitlements.get('aps-environment') == 'production',
              'Push Notifications (production): enable it on the App ID, then make the profile again (D184)')
        check('com.apple.developer.associated-domains' in entitlements,
              'Associated Domains: enable it on the App ID, then make the profile again (D230)')
    else:
        check('aps-environment' not in entitlements, 'no Push Notifications entitlement')
    check(entitlements.get('get-task-allow') is False, 'distribution profile (debugging not allowed)')
    if ad_hoc:
        check(len(profile.get('ProvisionedDevices', [])) >= 1 and not profile.get('ProvisionsAllDevices'), 'Ad Hoc profile (lists devices, not enterprise)')
    else:
        check('ProvisionedDevices' not in profile and not profile.get('ProvisionsAllDevices'),
              'App Store profile (no device list, not enterprise)')
    check(bool(expires) and expires > now, 'not expired')
    check(len(profile.get('DeveloperCertificates', [])) >= 1, 'trusts at least one certificate')
    print(f'RESULT: {"OK" if not failures else f"{len(failures)} problem(s)"}')
    return 1 if failures else 0


if __name__ == '__main__':
    sys.exit(main())
