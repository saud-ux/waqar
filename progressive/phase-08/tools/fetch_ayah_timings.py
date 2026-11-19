#!/usr/bin/env python3
"""Fetch MP3Quran per-ayah timings for the app's reciters whose timed recording is the same
recording the app streams (same moshaf folder), and write a compact bundle file.

Usage: python3 fetch_ayah_timings.py <verified_tracks.json> <out.json>

Only reciters whose `folder_url` in /ayat_timing/reads equals the folder of every verified track
are written. Each surah is checked: ayahs 1..N present once, start times increasing.
"""
import json
import sys
import time
import urllib.request
from datetime import datetime, timezone

API = "https://www.mp3quran.net/api/v3/ayat_timing"


def get(url):
    for attempt in range(4):
        try:
            with urllib.request.urlopen(url, timeout=60) as r:
                return json.load(r)
        except Exception:
            if attempt == 3:
                raise
            time.sleep(2 ** attempt)


def main(verified_path, out_path):
    verified = json.load(open(verified_path, encoding="utf-8"))
    by_moshaf = {}
    for t in verified["tracks"]:
        folder = t["url"].rsplit("/", 1)[0] + "/"
        entry = by_moshaf.setdefault(t["moshaf"], {"reciter": t["reciter"], "folders": set()})
        entry["folders"].add(folder)

    reads = get(API + "/reads")
    reads = reads if isinstance(reads, list) else next(v for v in reads.values() if isinstance(v, list))
    out = {
        "provider": "mp3quran.net",
        "source": API + "?surah={surah}&read={read}",
        "retrieved_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "note": "starts: each ayah's start in milliseconds (ayah 1 first); end: the last ayah's end.",
        "reciters": {},
    }
    for read in reads:
        local = by_moshaf.get(read["id"])
        if not local or local["folders"] != {read["folder_url"]}:
            continue
        surahs = {}
        for surah in range(1, 115):
            rows = [r for r in get(f"{API}?surah={surah}&read={read['id']}") if int(r["ayah"]) >= 1]
            rows.sort(key=lambda r: int(r["ayah"]))
            ayahs = [int(r["ayah"]) for r in rows]
            starts = [int(r["start_time"]) for r in rows]
            assert ayahs == list(range(1, len(ayahs) + 1)), (read["id"], surah, "ayah numbers")
            assert all(a < b for a, b in zip(starts, starts[1:])), (read["id"], surah, "start order")
            surahs[str(surah)] = {"starts": starts, "end": int(rows[-1]["end_time"])}
        out["reciters"][local["reciter"]] = {"moshaf": read["id"], "folder": read["folder_url"], "surahs": surahs}
        print(local["reciter"], "ok", file=sys.stderr)
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(out, f, ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
