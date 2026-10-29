#!/usr/bin/env python3
"""WAQAR Phase 06: fetch OFFICIAL Umm al-Qura prayer timetables as validation references.

Source: the official Umm al-Qura calendar site (https://www.ummulqura.org.sa/, King Abdulaziz City
for Science and Technology). Its web app reads monthly timetables from
https://umqserv.kacst.gov.sa/api/v1/Prayer/GetPrayerByMonth and city coordinates from
https://www.ummulqura.org.sa/assets/data/cities.json. This script stores both byte-for-byte with
SHA-256 checksums, then derives one compact CSV used by the comparison tools and the iOS test.
Nothing is typed in by hand: every reference value comes from a stored raw response.

    python -X utf8 progressive/phase-07/tools/fetch_umq_reference.py            # fetch + derive
    python -X utf8 progressive/phase-07/tools/fetch_umq_reference.py --derive   # re-derive only

curl is used for HTTPS (this Windows Python has no CA bundle; see docs/KNOWN_ISSUES.md W7).
"""
import csv
import datetime as dt
import hashlib
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "progressive/phase-07/reference/umq_kacst"
RAW = OUT / "raw"
CSV_OUT = ROOT / "progressive/phase-08/WaqarXcodeStarter/AppTests/Fixtures/umq_kacst_reference_2026.csv"
SITE = "https://www.ummulqura.org.sa"
API = "https://umqserv.kacst.gov.sa/api/v1/Prayer/GetPrayerByMonth"
# Official city IDs from the site's cities.json (coordinates are taken from that file, not typed).
CITIES = {1001: "riyadh", 1002: "makkah", 1003: "madinah", 74: "jeddah",
          1005: "dammam", 1007: "tabuk", 1006: "abha", 1008: "hail"}
# Four seasons; March 2026 contains Ramadan 1447 and Shawwal, so it also checks the Ramadan Isha rule.
MONTHS = [(2026, 1), (2026, 3), (2026, 6), (2026, 9)]
ZONE = 3  # Saudi Arabia, UTC+3, no daylight saving


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def curl(url: str) -> bytes:
    return subprocess.run(["curl", "-sS", "--fail", "-m", "60", url], check=True, capture_output=True).stdout


def fetch() -> None:
    RAW.mkdir(parents=True, exist_ok=True)
    manifest = {"source": "Official Umm al-Qura calendar (KACST)", "site": SITE, "api": API,
                "retrieved_utc": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
                "files": []}
    cities_raw = curl(f"{SITE}/assets/data/cities.json")
    (RAW / "cities.json").write_bytes(cities_raw)
    manifest["files"].append({"path": "raw/cities.json", "url": f"{SITE}/assets/data/cities.json",
                              "bytes": len(cities_raw), "sha256": sha256(cities_raw)})
    cities = {c["id"]: c for c in json.loads(cities_raw)}
    for cid, key in CITIES.items():
        c = cities[cid]
        for year, month in MONTHS:
            url = f"{API}?lang=en&format=24&yg={year}&mg={month}&lat={c['latitude']}&lon={c['longitude']}&zone={ZONE}"
            body = curl(url)
            name = f"{key}_{year}-{month:02d}.json"
            (RAW / name).write_bytes(body)
            manifest["files"].append({"path": f"raw/{name}", "url": url, "bytes": len(body), "sha256": sha256(body)})
            print(f"{name}: {len(body)} bytes")
    (OUT / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")


def derive() -> int:
    manifest = json.loads((OUT / "manifest.json").read_text(encoding="utf-8"))
    for f in manifest["files"]:
        data = (OUT / f["path"]).read_bytes()
        if sha256(data) != f["sha256"]:
            print(f"checksum mismatch: {f['path']}")
            return 1
    cities = {c["id"]: c for c in json.loads((RAW / "cities.json").read_text(encoding="utf-8"))}
    rows = []
    for cid, key in CITIES.items():
        c = cities[cid]
        for year, month in MONTHS:
            for day in json.loads((RAW / f"{key}_{year}-{month:02d}.json").read_text(encoding="utf-8")):
                g, h, p = day["gregorianDate"], day["hijriDate"], day["prayerTimes"]
                rows.append([key, c["name_ar"], c["latitude"], c["longitude"],
                             f"{g['year']:04d}-{g['month']:02d}-{g['day']:02d}",
                             f"{h['year']:04d}-{h['month']:02d}-{h['day']:02d}",
                             p["fajr"], p["sunrise"], p["dhuhr"], p["asr"], p["maghrib"], p["isha"]])
    CSV_OUT.parent.mkdir(parents=True, exist_ok=True)
    with CSV_OUT.open("w", encoding="utf-8", newline="\n") as out:
        out.write("# Official Umm al-Qura timetables (KACST), derived by progressive/phase-07/tools/fetch_umq_reference.py\n")
        out.write(f"# Raw responses + SHA-256: progressive/phase-07/reference/umq_kacst/manifest.json (retrieved {manifest['retrieved_utc']}). Times are UTC+3.\n")
        w = csv.writer(out, lineterminator="\n")
        w.writerow(["city", "name_ar", "lat", "lon", "date", "hijri", "fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"])
        w.writerows(rows)
    print(f"{len(rows)} reference days written to {CSV_OUT.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    if "--derive" not in sys.argv:
        fetch()
    sys.exit(derive())
