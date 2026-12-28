#!/usr/bin/env python3
"""Two Ad Hoc profiles for the owner's own iPhone (2026-12-28; stdlib only; macOS or Linux runner).

  owner_iphone_profiles.py DIR DISTRIBUTION_SHA1

Through the App Store Connect API, with the key the uploads already use: registers the one iPhone in $OWNER_IPHONE_UDID
when it is not registered yet, and makes «WAQAR owner iPhone app» and «… widget» for that phone and the existing Apple
Distribution certificate (by its SHA-1). Profiles of these two names are replaced; nothing else on the account is read
for changing, changed or removed, and no certificate is made. Writes DIR/app.mobileprovision and DIR/widget.mobileprovision.

Never prints the UDID, the key or a token. Environment: OWNER_IPHONE_UDID, ASC_KEY_ID, ASC_ISSUER_ID, ASC_PRIVATE_KEY.
"""
from __future__ import annotations

import base64
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

API = 'https://api.appstoreconnect.apple.com/v1/'
NAMES = {'app': ('com.saudux.waqar', 'WAQAR owner iPhone app'), 'widget': ('com.saudux.waqar.widgets', 'WAQAR owner iPhone widget')}


def b64(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b'=').decode()


def raw_signature(der: bytes) -> bytes:
    """ES256 wants r and s, 32 bytes each; openssl gives them as an ASN.1 sequence."""
    at, out = 2, b''
    for _ in range(2):
        size = der[at + 1]
        out += der[at + 2:at + 2 + size].lstrip(b'\0').rjust(32, b'\0')
        at += 2 + size
    return out


def token(key_id: str, issuer: str, key: str) -> str:
    now = int(time.time())
    text = '.'.join(b64(json.dumps(part).encode()) for part in (
        {'alg': 'ES256', 'kid': key_id, 'typ': 'JWT'}, {'iss': issuer, 'iat': now, 'exp': now + 600, 'aud': 'appstoreconnect-v1'}))
    with tempfile.NamedTemporaryFile('w', suffix='.p8') as file:
        os.chmod(file.name, 0o600)
        file.write(key.strip() + '\n')
        file.flush()
        der = subprocess.run(['openssl', 'dgst', '-sha256', '-sign', file.name], input=text.encode(), check=True, capture_output=True).stdout
    return f'{text}.{b64(raw_signature(der))}'


class Apple:
    def __init__(self, bearer: str):
        self.bearer = bearer

    def call(self, method: str, path: str, body: dict | None = None, **query: str) -> dict:
        url = API + path + ('?' + urllib.parse.urlencode(query) if query else '')
        request = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body else None,
                                         headers={'Authorization': f'Bearer {self.bearer}', 'Content-Type': 'application/json'})
        try:
            with urllib.request.urlopen(request, timeout=60) as answer:
                return json.loads(answer.read() or b'{}')
        except urllib.error.HTTPError as error:
            errors = json.loads(error.read() or b'{}').get('errors', [])
            said = '; '.join(e.get('title', '') for e in errors) or 'no reason given'
            sys.exit(f'::error::Apple refused {method} {path.split("/")[0]} ({error.code}): {said}')


def profiles(apple: Apple, udid: str, sha1: str, out: Path) -> None:
    phone = next((d['id'] for d in apple.call('GET', 'devices', **{'limit': '200', 'filter[platform]': 'IOS'})['data']
                  if d['attributes']['udid'].lower() == udid.lower()), None)
    print('PASS the iPhone is already registered' if phone else 'PASS registering the iPhone')
    phone = phone or apple.call('POST', 'devices', {'data': {'type': 'devices', 'attributes': {
        'name': 'WAQAR owner iPhone', 'platform': 'IOS', 'udid': udid}}})['data']['id']
    certificate = next((c['id'] for c in apple.call('GET', 'certificates', limit='200')['data']
                        if hashlib.sha1(base64.b64decode(c['attributes'].get('certificateContent') or '')).hexdigest().upper() == sha1.upper()), None)
    if not certificate:
        sys.exit('::error::the distribution certificate in the keychain is not on the Apple account')
    old = {p['attributes']['name']: p['id'] for p in apple.call('GET', 'profiles', limit='200')['data']}
    for kind, (bundle, name) in NAMES.items():
        ids = [b['id'] for b in apple.call('GET', 'bundleIds', **{'filter[identifier]': bundle, 'limit': '200'})['data'] if b['attributes']['identifier'] == bundle]
        if len(ids) != 1:
            sys.exit(f'::error::{bundle} is not on the Apple account')
        if name in old:
            apple.call('DELETE', f'profiles/{old[name]}')
        made = apple.call('POST', 'profiles', {'data': {'type': 'profiles', 'attributes': {'name': name, 'profileType': 'IOS_APP_ADHOC'}, 'relationships': {
            'bundleId': {'data': {'type': 'bundleIds', 'id': ids[0]}}, 'certificates': {'data': [{'type': 'certificates', 'id': certificate}]},
            'devices': {'data': [{'type': 'devices', 'id': phone}]}}}})
        (out / f'{kind}.mobileprovision').write_bytes(base64.b64decode(made['data']['attributes']['profileContent']))
        print(f'PASS made «{name}»')


def main() -> int:
    if len(sys.argv) != 3 or not re.fullmatch(r'[0-9A-Fa-f]{40}', sys.argv[2]):
        print(__doc__)
        return 2
    udid = re.sub(r'\s', '', os.environ.get('OWNER_IPHONE_UDID', ''))
    if not re.fullmatch(r'[0-9A-Fa-f]{8}-[0-9A-Fa-f]{16}|[0-9A-Fa-f]{40}', udid):
        sys.exit('::error::OWNER_IPHONE_UDID is missing or is not an iPhone\'s UDID (8 characters, a dash, 16 characters)')
    print(f'::add-mask::{udid}')
    values = [os.environ.get(k, '').strip() for k in ('ASC_KEY_ID', 'ASC_ISSUER_ID', 'ASC_PRIVATE_KEY')]
    if not all(values):
        sys.exit('::error::ASC_KEY_ID, ASC_ISSUER_ID or ASC_PRIVATE_KEY is missing')
    profiles(Apple(token(*values)), udid, sys.argv[2], Path(sys.argv[1]))
    return 0


if __name__ == '__main__':
    sys.exit(main())
