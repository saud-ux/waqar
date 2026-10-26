#!/usr/bin/env python3
"""WAQAR: safe official Hafs data importer and offline SQLite (not a Quran text provider).

Requires an ACTUALLY DOWNLOADED, provenance-checked KFGQPC developer export.
Never manufactures ayah text. Search text is a separate normalized index.
"""
import argparse,csv,hashlib,json,re,sqlite3,sys,unicodedata,zipfile
from pathlib import Path

SURAH_LENGTHS = [7,286,200,176,120,165,206,75,129,109,123,111,43,52,99,128,111,110,98,135,112,78,118,64,77,227,93,88,69,60,34,30,73,54,45,83,182,88,75,85,54,53,89,59,37,35,38,29,18,45,60,49,62,55,78,96,29,22,24,13,14,11,11,18,12,12,30,52,52,44,28,28,20,56,40,31,50,40,46,42,29,19,36,25,22,17,19,26,30,20,15,21,11,8,8,19,5,8,8,11,11,8,3,9,5,4,7,3,6,3,5,4,5,6]
assert len(SURAH_LENGTHS)==114 and sum(SURAH_LENGTHS)==6236
COLUMNS=('sura_no','sura_name_ar','aya_no','page','jozz','line_start','line_end','aya_text_unicode','aya_text_emlaey')
ALIASES={'sura_no':['sura_no','surah_no','surah','sura','sura_number'], 'sura_name_ar':['sura_name_ar','surah_name_ar'],
         'aya_no':['aya_no','ayah_no','aya_number','verse'], 'page':['page','page_no','page_number'],
         'jozz':['jozz','juz','juz_no','juz_number'], 'line_start':['line_start','start_line'],
         'line_end':['line_end','end_line'], 'aya_text_unicode':['aya_text_unicode','ayah_text_unicode','text_uthmani'],
         'aya_text_emlaey':['aya_text_emlaey','aya_text_imlaei','text_imlaei']}

def digest(data):return hashlib.sha256(data).hexdigest()
def safe_norm(value):
    # Search index ONLY. Quranic display text is NEVER modified or normalized.
    value=unicodedata.normalize('NFKD',value)
    # Bidi marks (U+200E/U+200F/U+061C) occur in a few official imlaei strings; invisible, they only hurt matching.
    value=''.join(c for c in value if not unicodedata.combining(c) and c not in '\u200e\u200f\u061c\u0640\u06d6\u06d7\u06d8\u06d9\u06da\u06db\u06dc\u06dd\u06de\u06df\u06e0\u06e1\u06e2\u06e3\u06e4\u06e5\u06e6\u06e7\u06e8\u06e9\u06ea\u06eb\u06ec\u06ed')
    return re.sub(r'\s+',' ',value.translate(str.maketrans('أإآٱىؤئ','اااايوي'))).strip()
def load_rows(input_path,archive_member=None):
    path=Path(input_path);raw=path.read_bytes();archive_hash=digest(raw)
    name=path.name
    if path.suffix.lower()=='.zip':
        with zipfile.ZipFile(path) as z:
            members=[m for m in z.namelist() if m.lower().endswith(('.json','.csv')) and not m.startswith('__MACOSX')]
            if archive_member:
                if archive_member not in members:raise ValueError('Requested member does not exist')
                member=archive_member
            elif len(members)==1:member=members[0]
            else:raise ValueError('Archive has multiple JSON/CSV files; choose --archive-member explicitly: '+repr(members[:20]))
            if z.getinfo(member).file_size>100_000_000:raise ValueError('Unreasonably large source member')
            raw=z.read(member);name=member
    source_hash=digest(raw)
    s=raw.decode('utf-8-sig')
    if name.lower().endswith('.json'):
        obj=json.loads(s)
        if isinstance(obj,dict):
            for k in ('data','verses','ayahs','ayat','rows'):
                if isinstance(obj.get(k),list):obj=obj[k];break
        if not isinstance(obj,list):raise ValueError('Expected array of verse records')
        rows=obj
    elif name.lower().endswith('.csv'):
        rows=list(csv.DictReader(s.splitlines()))
    else:raise ValueError('Expected .json or .csv')
    return rows,archive_hash,source_hash

def convert(row):
    if not isinstance(row,dict):raise ValueError('Verse item must be object')
    lower={str(k).lower().strip():v for k,v in row.items()}
    out={}
    for col in COLUMNS:
        candidates=[k for k in ALIASES[col] if k in lower and lower[k] is not None]
        if not candidates:raise ValueError(f'Missing required official column {col}; available: {sorted(lower)}')
        out[col]=lower[candidates[0]]
    for k in ('sura_no','aya_no','page','jozz','line_start','line_end'):
        try:out[k]=int(out[k])
        except Exception as ex:raise ValueError(f'Invalid integer {k}: {out[k]!r}') from ex
    for k in ('aya_text_unicode','aya_text_emlaey','sura_name_ar'):
        if not isinstance(out[k],str) or not out[k].strip():raise ValueError('Blank text '+k)
    return out

def validate(rows,allow_fixture=False):
    parsed=[convert(row) for row in rows]
    seen=set();seq=[];pages=set();juz=set();errors=[]
    for r in parsed:
        s,a,p,j=r['sura_no'],r['aya_no'],r['page'],r['jozz']
        if not (1 <= s <= 114 and 1 <= a <= SURAH_LENGTHS[s-1]):
            errors.append(f'Out of range verse: {s}:{a}');continue
        if (s,a) in seen:errors.append(f'Duplicate: {s}:{a}')
        seen.add((s,a));seq.append((s,a));pages.add(p);juz.add(j)
        if not 1<=p<=604 or not 1<=j<=30:errors.append(f'Out of range page/juz: {s}:{a}')
        if r['line_start']<=0 or r['line_end']<r['line_start'] or r['line_end']>15:errors.append(f'Invalid line range: {s}:{a}')
        if not any('\u0600'<=c<='\u06ff' for c in r['aya_text_unicode']):errors.append(f'Missing Arabic script: {s}:{a}')
    if errors:raise ValueError('; '.join(errors[:8]))
    if not allow_fixture:
        expected={(s,a) for s,n in enumerate(SURAH_LENGTHS,1) for a in range(1,n+1)}
        if len(parsed)!=6236 or seen!=expected:
            missing=expected-seen
            raise ValueError(f'Incomplete Hafs Quran: {len(parsed)}/6236, missing={len(missing)}')
        if pages!=set(range(1,605)):raise ValueError(f'Mushaf pages incomplete: {len(pages)}/604')
        if juz!=set(range(1,31)):raise ValueError(f'Juz set incomplete: {len(juz)}/30')
        if seq!=sorted(seq):raise ValueError('Verse rows not in canonical order')
        if any(x['page']>y['page'] for x,y in zip(parsed,parsed[1:])):raise ValueError('Pages must be nondecreasing')
        if parsed[0]['page']!=1 or parsed[-1]['page']!=604:raise ValueError('Wrong first or last mushaf page')
        if next((r['page'] for r in parsed if r['sura_no']==2 and r['aya_no']==1),None)!=2:raise ValueError('Surah 2 must start on page 2')
    return parsed

def make_db(rows,out,metadata):
    path=Path(out);path.parent.mkdir(parents=True,exist_ok=True)
    if path.exists():path.unlink()
    con=sqlite3.connect(path)
    try:
        con.executescript("""PRAGMA journal_mode=DELETE;
        CREATE TABLE verse(sura INTEGER NOT NULL, aya INTEGER NOT NULL, sura_name_ar TEXT NOT NULL,
           page INTEGER NOT NULL, juz INTEGER NOT NULL, line_start INTEGER NOT NULL, line_end INTEGER NOT NULL,
           uthmani TEXT NOT NULL, imlaei TEXT NOT NULL, normalized_search TEXT NOT NULL,
           PRIMARY KEY(sura,aya));
        CREATE INDEX verse_page_idx ON verse(page,sura,aya);
        CREATE INDEX verse_juz_idx ON verse(juz,sura,aya);
        CREATE TABLE provenance(key TEXT PRIMARY KEY,value TEXT NOT NULL);""")
        con.executemany('INSERT INTO verse VALUES(?,?,?,?,?,?,?,?,?,?)',[(r['sura_no'],r['aya_no'],r['sura_name_ar'],r['page'],r['jozz'],r['line_start'],r['line_end'],r['aya_text_unicode'],r['aya_text_emlaey'],safe_norm(r['aya_text_emlaey'])) for r in rows])
        # FTS is intentionally separate from Quran text, and never rewrites text.
        con.execute('CREATE VIRTUAL TABLE verse_fts USING fts5(search_text,content="", tokenize="unicode61")')
        con.executemany('INSERT INTO verse_fts(rowid, search_text) VALUES(?,?)',[(i,safe_norm(r['aya_text_emlaey'])) for i,r in enumerate(rows,1)])
        for k,v in metadata.items():con.execute('INSERT INTO provenance VALUES(?,?)',(k,str(v)))
        con.commit()
        result=con.execute('PRAGMA integrity_check').fetchone()[0]
        assert result=='ok',result
    except Exception:
        con.close();path.unlink(missing_ok=True);raise
    finally:
        try:con.close()
        except:pass
    return path

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--input',required=True,help='Official locally downloaded JSON/CSV/ZIP')
    ap.add_argument('--archive-member',help='select a path inside ZIP when archive contains multiple formats')
    ap.add_argument('--out',required=True)
    ap.add_argument('--rights-manifest',help='Signed approval JSON; if missing, resulting DB stays blocked for publishing')
    ap.add_argument('--expected-source-sha256',help='Pin a verified local source checksum')
    ap.add_argument('--expected-archive-sha256',help='Require original official archive SHA256 when passing --input ZIP')
    ap.add_argument('--fixture',action='store_true',help='ONLY for synthetic test data, never for publishing')
    args=ap.parse_args()
    rows,archive_hash,source_hash=load_rows(args.input,args.archive_member)
    if args.expected_archive_sha256 and archive_hash.lower()!=args.expected_archive_sha256.lower():
        sys.exit('ERROR: archive SHA256 mismatch; check official KFGQPC download')
    if args.expected_source_sha256 and source_hash.lower()!=args.expected_source_sha256.lower():
        sys.exit('ERROR: Source SHA256 does not match pinned file')
    validated=validate(rows,allow_fixture=args.fixture)
    approved=False
    if args.rights_manifest and not args.fixture:
        rights=json.loads(Path(args.rights_manifest).read_text(encoding='utf-8'))
        approved=bool(rights.get('approved') is True and rights.get('reviewer') and rights.get('review_date') and rights.get('evidence_url') and rights.get('source_sha256')==source_hash and rights.get('archive_sha256')==archive_hash and rights.get('exact_text_reviewed') is True)
    state='TEST_FIXTURE_NEVER_PUBLISH' if args.fixture else ('VERIFIED_IMPORT_RIGHTS_REVIEWED' if approved else 'TECHNICALLY_VALID__RIGHTS_NOT_CLEARED')
    provenance={'state':state,'publisher':'King Fahd Glorious Quran Printing Complex','source_page':'https://qurancomplex.gov.sa/quran-dev/',
                'source_file_sha256':source_hash,'source_container_sha256':archive_hash,'format':'Hafs Unicode Uthmani',
                'verses':len(validated),'rights_approved':str(approved).lower()}
    p=make_db(validated,args.out,provenance)
    print(json.dumps({'database':str(p),'verses':len(validated),'state':state,'file_sha256':digest(p.read_bytes()),'source_sha256':source_hash},ensure_ascii=False,indent=2))
if __name__=='__main__':
    try:main()
    except (ValueError,KeyError,sqlite3.Error,zipfile.BadZipFile) as ex:sys.exit(f'WAQAR Quran import BLOCKED: {ex}')
