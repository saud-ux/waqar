#!/usr/bin/env python3
"""Builds and signs Waqar's seven Apple Wallet adhkar cards (D187).

    python3 build_passes.py --cert pass.cer --key pass.key --wwdr wwdr-g4.pem --out site/

Writes site/cards/<id>.pkpass for each card and site/all.pkpasses with all seven, the files the
cards page (waqarapp.com) and the app's «بطاقات المحفظة» download.

* The art is in art/: the strip of each card (its text, from the cards the owner approved), the
  app icon and the logo.
* The text on each card's back (texts.json) is the same text, so VoiceOver can read it and it can
  be copied. Ayat al-Kursi is the imlaei text of 2:255 from waqar_hafs.sqlite.
* The passes carry no web service, barcode or location: Wallet never calls us and nothing about
  the person is sent anywhere.
* The pass type certificate's private key never enters the repository. Keep it with the owner.
"""
import argparse, hashlib, json, os, subprocess, tempfile, zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
PASS_TYPE = 'pass.com.saudux.waqar.adhkar'
PAGE = 'https://waqarapp.com'

# The colours of the approved cards (l-* in the gallery).
CARDS = [
    ('kursi', 'آية الكرسي', (1, 69, 88)),
    ('morning', 'أذكار الصباح', (177, 61, 20)),
    ('evening', 'أذكار المساء', (48, 25, 53)),
    ('travel', 'دعاء السفر', (10, 93, 77)),
    ('sleep', 'دعاء النوم', (100, 0, 50)),
    ('home', 'دعاء الخروج', (85, 93, 142)),
    ('qadr', 'دعاء ليلة القدر', (175, 138, 21)),
]


def rgb(c):
    return 'rgb(%d, %d, %d)' % c


def team_of(cert_pem):
    out = subprocess.run(['openssl', 'x509', '-in', cert_pem, '-noout', '-subject', '-nameopt', 'sep_multiline'],
                         check=True, capture_output=True, text=True).stdout
    for line in out.splitlines():
        line = line.strip()
        if line.startswith('OU='):
            return line[3:]
    raise SystemExit('No team (OU) in the certificate')


def pass_json(n, card_id, name, colour, text, team):
    return {
        'formatVersion': 1,
        'passTypeIdentifier': PASS_TYPE,
        'teamIdentifier': team,
        'serialNumber': 'waqar-adhkar-' + card_id,
        'organizationName': 'وقار',
        'description': 'بطاقة ' + name + ' من وقار',
        # The card's name sits next to the logo, where Wallet keeps Arabic letters joined (owner, 2026-12-24,
        # with a picture of «أذكار المساء»: a header field spread its letters apart, and the number field
        # «' 3 '» showed marks like dots, «فيه مشكله ... تطلع فيها علامه النقطه»). No header or number field.
        'logoText': name,
        'foregroundColor': 'rgb(255, 255, 255)',
        'labelColor': rgb(tuple(round(v + (255 - v) * 0.72) for v in colour)),
        'backgroundColor': rgb(colour),
        'sharingProhibited': False,
        'storeCard': {
            'backFields': [
                {'key': 'text', 'label': name, 'value': text},
                {'key': 'about', 'label': 'من وقار',
                 'value': 'سبع بطاقات من أذكار اليوم والليلة، مجانية. تحذفها من Wallet متى ما بغيت.'},
                {'key': 'page', 'label': 'البطاقات كلها', 'value': PAGE,
                 'attributedValue': '<a href="%s">%s</a>' % (PAGE, PAGE.replace('https://', ''))},
            ],
        },
    }


def files_for(card_id, pj):
    art = os.path.join(HERE, 'art')
    files = {'pass.json': json.dumps(pj, ensure_ascii=False, indent=1).encode('utf-8')}
    for suffix in ('', '@2x', '@3x'):
        for name in ('icon', 'logo'):
            with open(os.path.join(art, name + suffix + '.png'), 'rb') as f:
                files[name + suffix + '.png'] = f.read()
        with open(os.path.join(art, '%s-strip%s.png' % (card_id, suffix)), 'rb') as f:
            files['strip' + suffix + '.png'] = f.read()
    return files


def sign(files, cert, key, wwdr):
    manifest = json.dumps({k: hashlib.sha1(v).hexdigest() for k, v in sorted(files.items())}, indent=1).encode()
    with tempfile.TemporaryDirectory() as tmp:
        m, s = os.path.join(tmp, 'manifest.json'), os.path.join(tmp, 'signature')
        open(m, 'wb').write(manifest)
        subprocess.run(['openssl', 'smime', '-binary', '-sign', '-certfile', wwdr, '-signer', cert, '-inkey', key,
                        '-in', m, '-out', s, '-outform', 'DER'], check=True)
        signature = open(s, 'rb').read()
    return dict(files, **{'manifest.json': manifest, 'signature': signature})


def zipped(path, files):
    with zipfile.ZipFile(path, 'w', zipfile.ZIP_DEFLATED) as z:
        for name, data in files.items():
            z.writestr(name, data)


def main():
    a = argparse.ArgumentParser()
    a.add_argument('--cert', required=True, help='pass.cer from the Apple Developer site (DER or PEM)')
    a.add_argument('--key', required=True)
    a.add_argument('--wwdr', required=True, help='Apple WWDR G4 intermediate, PEM')
    a.add_argument('--out', required=True)
    o = a.parse_args()

    with tempfile.TemporaryDirectory() as tmp:
        pem = os.path.join(tmp, 'pass.pem')
        raw = open(o.cert, 'rb').read()
        if b'BEGIN CERTIFICATE' in raw:
            open(pem, 'wb').write(raw)
        else:
            subprocess.run(['openssl', 'x509', '-inform', 'DER', '-in', o.cert, '-out', pem], check=True)
        team = team_of(pem)
        texts = json.load(open(os.path.join(HERE, 'texts.json'), encoding='utf-8'))
        os.makedirs(os.path.join(o.out, 'cards'), exist_ok=True)
        bundle = {}
        for n, (card_id, name, colour) in enumerate(CARDS, 1):
            signed = sign(files_for(card_id, pass_json(n, card_id, name, colour, texts[card_id], team)), pem, o.key, o.wwdr)
            path = os.path.join(o.out, 'cards', card_id + '.pkpass')
            zipped(path, signed)
            bundle['%d-%s.pkpass' % (n, card_id)] = open(path, 'rb').read()
            print('signed', path)
        # iOS 15+ adds several passes from one .pkpasses file (a zip of .pkpass files).
        zipped(os.path.join(o.out, 'all.pkpasses'), bundle)
        print('team', team)


if __name__ == '__main__':
    main()
