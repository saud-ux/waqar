#!/usr/bin/env python3
"""WAQAR Phase 06 (decision D10): build the bundled offline city list.

    python -X utf8 progressive/phase-07/tools/build_city_dataset.py <geonames-dir> [--fetch-wikidata]

Saudi Arabia plus the Gulf states Bahrain, the UAE, Qatar and Kuwait (owner, 2026-12-06, D186,
extending the Saudi-only D67 of 2026-11-19). Every populated place GeoNames lists in each country
is bundled. Places, coordinates and time zones: GeoNames (CC BY 4.0). Download these from
https://download.geonames.org/export/dump/ into <geonames-dir> (never committed): SA.zip, AE.zip,
QA.zip, KW.zip, BH.zip, countryInfo.txt, admin1CodesASCII.txt, and alternatenames/<CC>.zip for each
of those countries saved as alternateNames<CC>.zip (e.g. alternatenames/SA.zip -> alternateNamesSA.zip)

Arabic display names, in this order:
  1. a GeoNames alternate name tagged "ar" (preferred first; historic and colloquial excluded);
  2. the Arabic label of the Wikidata item linked to the GeoNames ID (property P1566). Wikidata is
     CC0. Labels are cached in progressive/phase-07/reference/wikidata_ar_labels.json, refreshed
     with --fetch-wikidata;
  3. in Arab League countries only, an untagged Arabic-script GeoNames name.
  Otherwise the English GeoNames name is shown. Cleaning only removes invisible bidi controls,
  harakat and tatweel. Names with non-Arabic letters (Persian/Urdu forms), Latin letters or
  brackets are rejected, and the next tier is used. The source of every name is recorded.

The official KACST list of Saudi cities and governorates
(progressive/phase-07/reference/umq_kacst/raw/cities.json) is used ONLY to choose and verify Saudi
coverage. None of its data is bundled.

Selection: every Saudi populated place in GeoNames (cities, towns and villages; never districts,
historical, abandoned or destroyed places), plus the GeoNames match of each KACST entry (same Arabic
name or English transliteration within 25 km). The same populated-place rule is applied to each Gulf
country (D186); KACST matching is Saudi only. No other country is included in the picker.

Output: App/Resources/Cities/waqar_cities.json + docs/content/CITY_DATASET_REPORT.md
"""
import datetime as dt
import hashlib
import io
import json
import math
import re
import subprocess
import sys
import time
import unicodedata
import zipfile
import zoneinfo
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "progressive/phase-08/WaqarXcodeStarter/App/Resources/Cities/waqar_cities.json"
REPORT = ROOT / "docs/content/CITY_DATASET_REPORT.md"
KACST = ROOT / "progressive/phase-07/reference/umq_kacst/raw/cities.json"
WIKIDATA_CACHE = ROOT / "progressive/phase-07/reference/wikidata_ar_labels.json"
WIKIDATA_ENDPOINT = "https://query.wikidata.org/sparql"
GCC = {"AE": "Asia/Dubai", "KW": "Asia/Kuwait", "QA": "Asia/Qatar", "BH": "Asia/Bahrain", "OM": "Asia/Muscat"}
SA_ZONE = "Asia/Riyadh"
# Countries whose populated places are bundled in the manual city picker: Saudi Arabia (every place,
# D67) plus the Gulf states the owner added on 2026-12-06 (D186): the UAE, Qatar, Kuwait and Bahrain.
# Oman is intentionally left out. Each Gulf country has a single IANA time zone (see GCC above).
GULF_COUNTRIES = ["AE", "QA", "KW", "BH"]
PICKER_COUNTRIES = ["SA"] + GULF_COUNTRIES
INTERNATIONAL_MIN_POPULATION = 500_000
SEATS = {"PPLC", "PPLA", "PPLA2", "PPLA3"}
SKIP_CODES = {"PPLX", "PPLH", "PPLQ", "PPLW"}  # sections, historical, abandoned, destroyed
HISTORIC_CODES = {"PPLH", "PPLQ", "PPLW"}
ARABIC = re.compile(r"[؀-ۿ]")
NEARBY_CACHE = Path(__file__).resolve().parents[1] / "reference/wikidata_ar_nearby.json"
NEARBY_RADIUS_KM = 5
ARAB_LEAGUE = {"SA", "AE", "KW", "QA", "BH", "OM", "YE", "IQ", "JO", "LB", "SY", "PS", "EG", "SD", "LY",
               "TN", "DZ", "MA", "MR", "SO", "DJ", "KM"}
INVISIBLE = re.compile(r"[‎‏‪-‮⁦-⁩؜﻿]")
HARAKAT = re.compile(r"[ً-ٰٟـ]")
ARABIC_NAME = re.compile(r"^[ء-غف-ي ]+$")  # Arabic letters and spaces only
# Owner review of the city picker (D94, 2026-11-20). OWNER_EXCLUDE: GeoNames entries left out of the
# list. OWNER_NAMES: the Arabic name shown for a GeoNames place, used before every other source
# (recorded as source "o"). Coordinates, time zones and population still come from GeoNames.
OWNER_EXCLUDE = {
    "101760",  # «سلطانة»: a district of Madinah that GeoNames lists with the whole city's population
}
OWNER_NAMES = {
    "109223": "المدينة المنورة", "105703": "حريملاء", "13631408": "حوطة بني تميم", "106837": "ضرماء",
    "104716": "ليلى", "109306": "الخرمة", "400320": "العيص", "107065": "ضرية", "292758": "العديد",
    "106085": "الحرجة", "106909": "ضباء", "109966": "البدع", "108051": "السليمي", "106468": "الغزالة",
    "108791": "العويقلية", "103012": "رفحاء", "110235": "أحد المسارحة", "109121": "المخواة",
    "392753": "صوير", "109563": "الحلوة", "397833": "البدائع",
    # Al-Jouf region (D95): its towns are marked reviewed so they lead a search for «الجوف».
    "102527": "سكاكا", "108648": "القريات", "101631": "طبرجل", "400461": "دومة الجندل",
    "109519": "العيساوية", "109726": "الحديثة", "392520": "النبك أبو قصر", "107919": "الطوير",
    "103331": "قارا", "399128": "خوعاء", "11816665": "عذفاء", "392752": "هديب", "392783": "زلوم",
    "392859": "الشويحطية", "104009": "مغيراء", "392755": "الرفيعة",
}
COLUMNS = ["geonameid", "name", "asciiname", "alternatenames", "latitude", "longitude", "feature_class",
           "feature_code", "country_code", "cc2", "admin1", "admin2", "admin3", "admin4", "population",
           "elevation", "dem", "timezone", "modified"]


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def read_dump(zpath: Path, member: str):
    with zipfile.ZipFile(zpath) as z, z.open(member) as raw:
        for line in io.TextIOWrapper(raw, encoding="utf-8"):
            yield dict(zip(COLUMNS, line.rstrip("\n").split("\t")))


def clean_arabic(name: str):
    """Invisible controls, harakat and tatweel removed; None unless only Arabic letters remain."""
    t = re.sub(r"\s+", " ", HARAKAT.sub("", INVISIBLE.sub("", unicodedata.normalize("NFC", name)))).strip()
    return t if t and ARABIC_NAME.match(t) else None


def arabic_key(text: str) -> str:
    """Folding used only to MATCH names (same rules as the app's search keys), plus the article."""
    t = clean_arabic(text) or ""
    t = t.translate(str.maketrans("أإآىةؤئ", "ااايهوي"))
    return re.sub(r"^ال", "", t).replace(" ", "")


def latin_key(text: str) -> str:
    t = "".join(c for c in unicodedata.normalize("NFKD", text) if not unicodedata.combining(c)).lower()
    t = re.sub(r"[‘’'`ʿʾ-]", " ", t)
    t = re.sub(r"\b(al|el|ad|adh|ar|as|ash|at|ath|az|an)\s+", "", t)
    return re.sub(r"[^a-z]", "", t)


def distance_km(a, b):
    p1, p2 = math.radians(a[0]), math.radians(b[0])
    dp, dl = p2 - p1, math.radians(b[1] - a[1])
    h = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * 6371 * math.asin(min(1, math.sqrt(h)))


def sparql(query):
    out = subprocess.run(["curl", "-sS", "--fail", "-m", "120", "-G", WIKIDATA_ENDPOINT,
                          "--data-urlencode", f"query={query}",
                          "-H", "Accept: application/sparql-results+json",
                          "-A", "offline-city-dataset-builder/1.0"],
                         check=True, capture_output=True).stdout
    return json.loads(out)["results"]["bindings"]


def strip_qualifier(label: str) -> str:
    """Wikidata labels sometimes add a bracketed nickname or qualifier ("عنيزة ( باريس نجد )"); keep the name."""
    return re.sub(r"\s*[(\[].*$", "", label).strip()


def latin_skeleton(text: str) -> str:
    """Consonants only, doubled letters collapsed: "Tanomah" and "Tanumah" both give "tnmh"."""
    return re.sub(r"(.)\1+", r"\1", re.sub(r"[aeiouy]", "", latin_key(text)))


def fetch_wikidata_nearby(places):
    """Caches, for Saudi places with no Arabic name, EVERY Wikidata item in Saudi Arabia (P17 = Q851)
    within NEARBY_RADIUS_KM that has Arabic and English labels. Which candidate (if any) is accepted
    is decided in `nearby_match`, so the rule can be reviewed and re-applied without refetching."""
    cache = json.loads(NEARBY_CACHE.read_text(encoding="utf-8")) if NEARBY_CACHE.exists() else {"places": {}}
    for r in places:
        gid = r["geonameid"]
        if isinstance(cache["places"].get(gid), list):
            continue
        query = ('SELECT ?item ?ar ?en ?dist WHERE { SERVICE wikibase:around { ?item wdt:P625 ?loc . '
                 f'bd:serviceParam wikibase:center "Point({r["longitude"]} {r["latitude"]})"^^geo:wktLiteral . '
                 f'bd:serviceParam wikibase:radius "{NEARBY_RADIUS_KM}" . bd:serviceParam wikibase:distance ?dist . }} '
                 '?item wdt:P17 wd:Q851 . ?item rdfs:label ?ar FILTER(LANG(?ar) = "ar") '
                 '?item rdfs:label ?en FILTER(LANG(?en) = "en") } ORDER BY ?dist')
        rows = None
        for attempt in range(4):   # the public endpoint rate-limits long runs: back off, then skip
            try:
                rows = sparql(query)
                break
            except subprocess.CalledProcessError:
                time.sleep(15 * (attempt + 1))
        if rows is None:
            print(f"nearby {r['name']}: skipped (endpoint refused)", flush=True)
            continue
        cache["places"][gid] = [{"qid": b["item"]["value"].rsplit("/", 1)[-1], "ar": b["ar"]["value"],
                                 "en": b["en"]["value"], "distance_km": round(float(b["dist"]["value"]), 2)}
                                for b in rows]
        print(f"nearby {r['name']}: {len(cache['places'][gid])} candidates", flush=True)
        time.sleep(1)
        if len(cache["places"]) % 50 == 0:   # keep progress if the run stops
            NEARBY_CACHE.write_text(json.dumps(cache, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")
    cache.update({"source": f"Wikidata (CC0 1.0): items in Saudi Arabia within {NEARBY_RADIUS_KM} km of each place",
                  "endpoint": WIKIDATA_ENDPOINT,
                  "retrieved_utc": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")})
    cache["places"] = dict(sorted(cache["places"].items(), key=lambda kv: int(kv[0])))
    NEARBY_CACHE.write_text(json.dumps(cache, ensure_ascii=False, indent=1) + "\n", encoding="utf-8", newline="\n")


def nearby_match(candidates, names):
    """The nearest candidate whose English label is the same transliteration (exactly, or with the
    same consonant skeleton) as one of the GeoNames names, and whose Arabic label is a clean name.
    Location (within the radius) AND name must both agree."""
    keys = {latin_key(n) for n in names} - {""}
    skeletons = {latin_skeleton(n) for n in names} - {""}
    for c in sorted(candidates or [], key=lambda c: c["distance_km"]):
        ar = clean_arabic(strip_qualifier(c["ar"]))
        if ar and (latin_key(c["en"]) in keys or (len(latin_skeleton(c["en"])) >= 3 and latin_skeleton(c["en"]) in skeletons)):
            return dict(c, ar=ar)
    return None


def fetch_wikidata(ids, merge=False):
    existing = json.loads(WIKIDATA_CACHE.read_text(encoding="utf-8")) if merge and WIKIDATA_CACHE.exists() else {}
    labels = dict(existing.get("labels", {}))
    ids = sorted(set(ids) - set(labels), key=int)
    for i in range(0, len(ids), 250):
        values = " ".join(f'"{g}"' for g in ids[i:i + 250])
        query = (f'SELECT ?g ?item ?label WHERE {{ VALUES ?g {{ {values} }} ?item wdt:P1566 ?g . '
                 f'?item rdfs:label ?label FILTER(LANG(?label) = "ar") }}')
        for b in sparql(query):
            g, q = b["g"]["value"], b["item"]["value"].rsplit("/", 1)[-1]
            # One GeoNames ID can be claimed by several items: keep the lowest Q-number, deterministic.
            if g not in labels or int(q[1:]) < int(labels[g][0][1:]):
                labels[g] = [q, b["label"]["value"]]
        print(f"wikidata {min(i + 250, len(ids))}/{len(ids)}")
    now = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    history = existing.get("retrievals") or ([existing["retrieved_utc"]] if existing.get("retrieved_utc") else [])
    WIKIDATA_CACHE.write_text(json.dumps({
        "source": "Wikidata (CC0 1.0), Arabic labels of items linked by GeoNames ID (P1566)",
        "endpoint": WIKIDATA_ENDPOINT,
        "retrieved_utc": now,
        "retrievals": history + [now],
        "labels": dict(sorted(labels.items(), key=lambda kv: int(kv[0])))}, ensure_ascii=False, indent=0) + "\n",
        encoding="utf-8", newline="\n")


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if len(args) != 1:
        print(__doc__)
        return 2
    src = Path(args[0])
    files = ([f"{cc}.zip" for cc in PICKER_COUNTRIES] + ["countryInfo.txt", "admin1CodesASCII.txt"]
             + [f"alternateNames{cc}.zip" for cc in PICKER_COUNTRIES])
    checksums = {f: sha256(src / f) for f in files}

    countries = {}
    for line in (src / "countryInfo.txt").read_text(encoding="utf-8").splitlines():
        if line.startswith("#") or not line.strip():
            continue
        c = line.split("\t")
        countries[c[0]] = {"en": c[4], "geonameid": c[16]}
    admin1 = {}
    for line in (src / "admin1CodesASCII.txt").read_text(encoding="utf-8").splitlines():
        code, name, _ascii, gid = line.split("\t")
        admin1[code] = {"en": name, "geonameid": gid}

    selected, reasons, saudi_pool = {}, Counter(), []

    def take(row, reason):
        if row["geonameid"] in OWNER_EXCLUDE:
            return
        if row["geonameid"] not in selected:
            selected[row["geonameid"]] = row
            reasons[reason] += 1

    for cc in PICKER_COUNTRIES:
        for r in read_dump(src / f"{cc}.zip", f"{cc}.txt"):
            # Candidates for matching the official KACST list: populated places (including city
            # districts, PPLX) and governorates (ADM2), but never historical or abandoned places.
            if cc == "SA" and ((r["feature_class"] == "P" and r["feature_code"] not in HISTORIC_CODES)
                               or r["feature_code"] == "ADM2"):
                saudi_pool.append(r)
            if r["feature_class"] != "P" or r["feature_code"] in SKIP_CODES:
                continue
            if r["feature_code"] == "PPLX":   # a district of a city, not a place of its own
                continue
            take(r, "saudi" if cc == "SA" else "gulf")

    country_of = {r["geonameid"]: r["country_code"] for r in list(selected.values()) + saudi_pool}
    wanted = set(country_of) | {c["geonameid"] for c in countries.values()} | {a["geonameid"] for a in admin1.values()}
    if "--fetch-wikidata" in sys.argv:
        fetch_wikidata(wanted)
    if "--fetch-wikidata-new" in sys.argv:   # only IDs never looked up before (districts, governorates)
        fetch_wikidata({r["geonameid"] for r in saudi_pool if r["feature_code"] in ("ADM2", "PPLX")}, merge=True)
    if "--fetch-wikidata-missing" in sys.argv:   # every selected place with no cached label yet
        fetch_wikidata(wanted, merge=True)
    if "--fetch-wikidata-gulf" in sys.argv:   # only Gulf (D186) IDs: leaves the Saudi labels untouched
        fetch_wikidata({g for g, r in selected.items() if r["country_code"] in GULF_COUNTRIES}, merge=True)
    wikidata = json.loads(WIKIDATA_CACHE.read_text(encoding="utf-8")) if WIKIDATA_CACHE.exists() else {"labels": {}}
    nearby = {}

    def latin_names_list(r):
        return [r["name"], r["asciiname"]] + [n for n in r["alternatenames"].split(",") if n and not ARABIC.search(n)]

    geonames_ar = defaultdict(list)
    for cc in PICKER_COUNTRIES:
        with zipfile.ZipFile(src / f"alternateNames{cc}.zip") as z, z.open(f"{cc}.txt") as raw:
            for line in io.TextIOWrapper(raw, encoding="utf-8"):
                f = line.rstrip("\n").split("\t")
                if len(f) < 8 or f[2] not in ("ar", "") or f[1] not in wanted or f[6] == "1" or f[7] == "1":
                    continue
                name = clean_arabic(f[3])
                if name:
                    tier = (0 if f[4] == "1" else 1) if f[2] == "ar" else 3
                    geonames_ar[f[1]].append((tier, int(f[0]), name))

    def candidates(gid):
        """[(tier, name, source)] in priority order: g = GeoNames ar, w = Wikidata, u = GeoNames untagged."""
        out = [(t, n, "g") for t, _, n in sorted(geonames_ar.get(gid, [])) if t < 3]
        label = wikidata["labels"].get(gid)
        if label and clean_arabic(strip_qualifier(label[1])):
            out.append((2, clean_arabic(strip_qualifier(label[1])), "w"))
        near = nearby.get(gid)
        if near and clean_arabic(near["ar"]):
            out.append((2.5, clean_arabic(near["ar"]), "n"))
        if gid not in country_of or country_of[gid] in ARAB_LEAGUE:
            out += [(t, n, "u") for t, _, n in sorted(geonames_ar.get(gid, [])) if t == 3]
        return sorted(out, key=lambda c: c[0])

    def arabic_name(gid, place=True):
        if place and gid in OWNER_NAMES:
            return (OWNER_NAMES[gid], "o")
        c = candidates(gid)
        if not c:
            return ("", "")
        name = c[0][1]
        # A name sometimes carries an administrative prefix: a Wikidata label naming the governorate
        # item ("محافظة رابغ"), or, in the UAE only, a GeoNames label naming the emirate ("إمارة
        # الشارقة"). A populated place shows the town's own name, so that prefix is dropped for places
        # only. In Saudi Arabia «إمارة …» is part of some places' own names and is kept (D186).
        prefixes = ("محافظة ", "إمارة ") if country_of.get(gid) == "AE" else ("محافظة ",)
        for prefix in prefixes:
            if place and name.startswith(prefix) and len(name) > len(prefix):
                name = name[len(prefix):]
                break
        return (name, c[0][2])

    kacst_report = []
    if KACST.exists():
        for o in json.loads(KACST.read_text(encoding="utf-8")):
            key, en, here = arabic_key(o["name_ar"]), latin_key(o.get("name_en") or ""), (o["latitude"], o["longitude"])
            # Rules, in order: (1) a populated place with the same name within 25 km; (2) one within
            # 50 km (official points for governorates are not always at the town); (3) a governorate
            # (ADM2) with the same Arabic name whose GeoNames point lies within 25 km of the official
            # point, i.e. two independent sources agree on where the governorate's seat is.
            # Spelling variants of the same transliteration ("Al Khurma" / "Al Khurmah") are accepted for
            # populated places within 25 km only: consonant skeleton equal, final ta-marbuta "h" ignored.
            skeleton = latin_skeleton(o.get("name_en") or "").rstrip("h")
            hits = []
            for r in saudi_pool:
                d = distance_km(here, (float(r["latitude"]), float(r["longitude"])))
                same_ar = any(arabic_key(n) == key for _, n, _ in candidates(r["geonameid"]))
                same_en = bool(en) and en in (latin_key(r["name"]), latin_key(r["asciiname"]))
                same_skeleton = (len(skeleton) >= 3 and d <= 25 and r["feature_class"] == "P"
                                 and skeleton in (latin_skeleton(r["name"]).rstrip("h"), latin_skeleton(r["asciiname"]).rstrip("h")))
                if same_ar or ((same_en or same_skeleton) and r["feature_class"] == "P"):
                    hits.append((d, r))
            places = sorted((h for h in hits if h[1]["feature_class"] == "P"), key=lambda h: h[0])
            governorates = sorted((h for h in hits if h[1]["feature_code"] == "ADM2"), key=lambda h: h[0])
            best, rule = None, None
            if places and places[0][0] <= 25:
                best, rule = places[0], "place_25km"
            elif places and places[0][0] <= 50:
                best, rule = places[0], "place_50km"
            elif governorates and governorates[0][0] <= 25:
                best, rule = governorates[0], "governorate_25km"
            if best:
                take(best[1], "saudi_official_" + rule)
            kacst_report.append((o["name_ar"], o["type"], best[1]["geonameid"] if best else None,
                                 rule, round(best[0], 1) if best else None,
                                 f'{best[1]["name"]} ({best[1]["feature_code"]})' if best else None))

    if "--fetch-wikidata-nearby" in sys.argv:
        fetch_wikidata_nearby([r for g, r in selected.items() if r["country_code"] == "SA" and not candidates(g)])
    if NEARBY_CACHE.exists():
        for g, found in json.loads(NEARBY_CACHE.read_text(encoding="utf-8"))["places"].items():
            raw = selected.get(g)
            match = nearby_match(found, latin_names_list(raw)) if raw and isinstance(found, list) else None
            if match:
                nearby[g] = match

    iana = zoneinfo.available_timezones()
    zones, cities, problems, regions, sources = [], [], [], {}, Counter()
    for gid, r in sorted(selected.items(), key=lambda kv: (kv[1]["country_code"], -int(kv[1]["population"] or 0))):
        tz, cc = r["timezone"], r["country_code"]
        lat, lon = float(r["latitude"]), float(r["longitude"])
        if tz not in iana:
            problems.append(f"{gid} {r['name']} ({cc}): unknown time zone {tz!r}")
            continue
        if (cc == "SA" and tz != SA_ZONE) or (cc in GCC and tz != GCC[cc]):
            problems.append(f"{gid} {r['name']} ({cc}): time zone {tz} is not the country's zone")
            continue
        if not (-90 <= lat <= 90 and -180 <= lon <= 180):
            problems.append(f"{gid} {r['name']} ({cc}): invalid coordinates")
            continue
        if tz not in zones:
            zones.append(tz)
        region = f"{cc}.{r['admin1']}"
        if region in admin1 and region not in regions:
            regions[region] = [arabic_name(admin1[region]["geonameid"], place=False)[0], admin1[region]["en"]]
        name_ar, source = arabic_name(gid)
        sources[source or "none"] += 1
        cities.append([int(gid), name_ar, r["name"], cc, region if region in admin1 else "",
                       round(lat, 4), round(lon, 4), zones.index(tz), int(r["population"] or 0), source])
    used = sorted({c[3] for c in cities})
    payload = {
        "source": "GeoNames (geonames.org) CC BY 4.0; Arabic labels partly from Wikidata (CC0)",
        "attribution": "بيانات المدن من GeoNames (geonames.org) بترخيص CC BY 4.0، وبعض الأسماء العربية من Wikidata (CC0).",
        "licence_urls": ["https://creativecommons.org/licenses/by/4.0/", "https://creativecommons.org/publicdomain/zero/1.0/"],
        "geonames_files_sha256": checksums,
        "wikidata_retrieved_utc": wikidata.get("retrieved_utc"),
        "fields": ["geonameid", "name_ar", "name_en", "country", "region", "lat", "lon", "zone", "population",
                   "name_ar_source"],
        "zones": zones,
        "countries": {cc: [arabic_name(countries[cc]["geonameid"], place=False)[0], countries[cc]["en"]] for cc in used},
        "regions": regions, "cities": cities}
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(json.dumps(payload, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8", newline="\n")

    by_country = Counter(c[3] for c in cities)
    names = Counter((c[1] or c[2], c[3]) for c in cities)
    duplicates = sorted(f"{n} ({cc})" for (n, cc), k in names.items() if k > 1)
    matched = [k for k in kacst_report if k[2]]
    write_report(payload, checksums, by_country, sources, duplicates, kacst_report, matched, problems, reasons, wikidata)
    print(json.dumps({"cities": len(cities), "countries": len(used), "zones": len(zones),
                      "name_sources": sources, "duplicates_same_country": len(duplicates),
                      "kacst_matched": f"{len(matched)}/{len(kacst_report)}", "problems": len(problems),
                      "bytes": OUT.stat().st_size, "reasons": reasons}, ensure_ascii=False))
    return 0


def write_report(payload, checksums, by_country, sources, duplicates, kacst, matched, problems, reasons, wikidata):
    n = len(payload["cities"])
    L = ["# City dataset report (decision D10)", "",
         "Generated by `progressive/phase-07/tools/build_city_dataset.py`.",
         "Bundled file: `App/Resources/Cities/waqar_cities.json`.", "",
         "## Sources and licences", "",
         "| Data | Source | Licence | Version / retrieved |", "|---|---|---|---|",
         "| Places, coordinates, time zones, English names, most Arabic names | GeoNames, https://www.geonames.org | CC BY 4.0, attribution required (GeoNames `readme.txt`) | daily dump of 2026-12-06 |",
         f"| Arabic labels missing from GeoNames | Wikidata, items linked by GeoNames ID (P1566) | CC0 1.0 | {', '.join(wikidata.get('retrievals') or [str(wikidata.get('retrieved_utc'))])} (cached in `progressive/phase-07/reference/wikidata_ar_labels.json`) |",
         f"| Arabic labels for Saudi places still without one | Wikidata items in Saudi Arabia within {NEARBY_RADIUS_KM} km whose English label equals the GeoNames transliteration (both required) | CC0 1.0 | cached in `progressive/phase-07/reference/wikidata_ar_nearby.json` |",
         "",
         "Attribution is shown in the app under المزيد ← المصادر والتراخيص, and is stored in the dataset.", "",
         "**GeoNames input checksums (SHA-256):**", "",
         "| File | SHA-256 |", "|---|---|"]
    L += [f"| `{f}` | `{h}` |" for f, h in checksums.items()]
    L += ["", "## Contents", "",
          f"- **Size:** {n} places in {len(payload['countries'])} countries; {len(payload['zones'])} IANA time zones.",
          "- **Per country:** " + ", ".join(f"{cc} {by_country[cc]}" for cc in payload["countries"]) + ".",
          f"- **Selection:** {dict(reasons)}.",
          f"- **Arabic name source:** GeoNames `ar` {sources['g']}, Wikidata by GeoNames ID {sources['w']}, Wikidata by location + English name {sources['n']}, GeoNames untagged (Arab League) {sources['u']}, owner review (D94) {sources['o']}.",
          f"- **No Arabic name:** {sources['none']} places show the English name.",
          f"- **Same name twice in one country:** {len(duplicates)}. The picker tells them apart by region. Examples: {', '.join(duplicates[:10]) or 'none'}.",
          "", "## Validation", "",
          "- **Time zones:** every identifier exists in the IANA database (Python `zoneinfo` on the build machine). The iOS",
          "  test also checks `TimeZone(identifier:)` on the Simulator.",
          "- **Saudi Arabia and GCC:** every place uses its country's single zone (Riyadh, Dubai, Kuwait, Qatar,",
          "  Bahrain, Muscat).",
          "- **Coordinates:** within ±90° / ±180°.",
          "- **Display names:** contain only Arabic letters. Invisible bidi controls, harakat and tatweel are removed;",
          "  names with Persian/Urdu letters, Latin letters or brackets are rejected.",
          f"- **Excluded records:** {len(problems)}.", ""]
    L += [f"  - {p}" for p in problems[:40]]
    L += ["", "## Saudi coverage against the official KACST city and governorate list", "",
          f"- **Matched:** {len(matched)} of {len(kacst)} official entries. "
          + ", ".join(f"{rule} {count}" for rule, count in sorted(Counter(k[3] for k in matched).items())) + ".",
          "- **Rules, in order:**",
          "  1. a populated place with the same Arabic name or English transliteration within 25 km;",
          "  2. the same within 50 km;",
          "  3. a governorate (GeoNames ADM2) with the same Arabic name whose GeoNames point is within 25 km of the official",
          "     point, so two independent sources agree on the seat.",
          "- KACST's list was used only to choose and verify places. None of its data is bundled.", "",
          "**Governorate points:** prayer times use the governorate's GeoNames point, not a town. "
          + ", ".join(f"{name} ({d} km)" for name, kind, g, rule, d, _ in kacst if rule == "governorate_25km") + ".", "",
          "**Unmatched:** GeoNames has no place or governorate with that name near the official point. Users can choose the",
          "nearest listed place, or use GPS.", ""]
    L += [f"- {name} ({kind})" for name, kind, g, rule, d, _ in kacst if not g]
    L += ["", "**Match audit** (official entry → GeoNames feature, distance, rule):", "",
          "| Official | GeoNames | km | Rule |", "|---|---|---|---|"]
    L += [f"| {name} | {feature} | {d} | {rule} |" for name, kind, g, rule, d, feature in kacst if g]
    L += ["", "## Owner review", "",
          "- The Arabic names come from GeoNames and Wikidata contributors; a native-speaker review is recommended before",
          "  public release.",
          "- These places have no Arabic name in either source, so they show the English name. An owner-reviewed",
          "  Arabic list could fill them; no names were invented:"]
    for cc in payload["countries"]:
        unnamed = [c[2] for c in payload["cities"] if c[3] == cc and not c[1]]
        if unnamed:
            L.append(f"  - **{cc}** ({len(unnamed)}): " + ", ".join(unnamed) + ".")
    L += ["- Searching never changes displayed names: normalization applies only to search keys.", ""]
    REPORT.write_text("\n".join(L), encoding="utf-8", newline="\n")


if __name__ == "__main__":
    sys.exit(main())
