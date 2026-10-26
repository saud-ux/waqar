#!/usr/bin/env python3
"""WAQAR: reproducible validation report for the official KFGQPC Hafs developer archive.

Reads the ORIGINAL archive (never edits or normalizes Quran text), cross-checks the CSV and
JSON exports, and writes a JSON + Markdown report. Exits non-zero on any failed check.

    python -X utf8 progressive/phase-05/tools/validate_official_hafs.py \
        --archive kfgqpc_hafs_v30.zip --expected-sha256 <published sha256> --report-dir docs/content
"""
import argparse, csv, hashlib, io, json, sys, unicodedata, zipfile
from datetime import datetime, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from import_official_hafs import SURAH_LENGTHS, convert  # noqa: E402

# Tanzil-style juz' starts (surah, ayah). INFORMATIONAL ONLY: the Madinah Mushaf published by
# KFGQPC places several boundaries differently; the official metadata is authoritative.
JUZ_STARTS_TANZIL = [(1, 1), (2, 142), (2, 253), (3, 93), (4, 24), (4, 148), (5, 82), (6, 111), (7, 88), (8, 41),
              (9, 93), (11, 6), (12, 53), (15, 1), (17, 1), (18, 75), (21, 1), (23, 1), (25, 21), (27, 56),
              (29, 46), (33, 31), (36, 28), (39, 32), (41, 47), (46, 1), (51, 31), (58, 1), (67, 1), (78, 1)]
END_MARK = "۝"   # ARABIC END OF AYAH
ARABIC_INDIC = "٠١٢٣٤٥٦٧٨٩"


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def load(archive: zipfile.ZipFile, suffix: str):
    member = next(m for m in archive.namelist() if m.lower().endswith(suffix))
    raw = archive.read(member)
    text = raw.decode("utf-8-sig")
    rows = json.loads(text) if suffix == ".json" else list(csv.DictReader(io.StringIO(text)))
    return member, sha256(raw), [convert(r) for r in rows], rows


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--archive", required=True)
    ap.add_argument("--expected-sha256", required=True)
    ap.add_argument("--report-dir", required=True)
    args = ap.parse_args()

    blob = Path(args.archive).read_bytes()
    checks = []
    notes = []

    def check(name, ok, detail=""):
        checks.append({"check": name, "result": "PASS" if ok else "FAIL", "detail": detail})

    archive_sha = sha256(blob)
    check("archive SHA-256 equals the value published on the official page",
          archive_sha == args.expected_sha256.lower(), archive_sha)
    z = zipfile.ZipFile(io.BytesIO(blob))
    csv_member, csv_sha, rows, raw_csv = load(z, ".csv")
    json_member, json_sha, rows_json, _ = load(z, ".json")

    keys = [(r["sura_no"], r["aya_no"]) for r in rows]
    expected = [(s, a) for s, n in enumerate(SURAH_LENGTHS, 1) for a in range(1, n + 1)]
    check("6,236 ayahs, no missing or duplicate (surah, ayah) keys, canonical order",
          keys == expected, f"{len(rows)} rows, {len(set(keys))} unique keys")
    check("114 surahs", len({s for s, _ in keys}) == 114)
    for s, n in enumerate(SURAH_LENGTHS, 1):
        got = sum(1 for k in keys if k[0] == s)
        if got != n:
            check(f"surah {s} ayah count", False, f"{got} != {n}")
    check("every surah has the canonical ayah count", all(sum(1 for k in keys if k[0] == s) == n
                                                          for s, n in enumerate(SURAH_LENGTHS, 1)))

    pages = [r["page"] for r in rows]
    check("604 pages, each present, nondecreasing, first 1 and last 604",
          set(pages) == set(range(1, 605)) and pages == sorted(pages) and pages[0] == 1 and pages[-1] == 604)
    juz = [r["jozz"] for r in rows]
    check("30 juz', each present and nondecreasing", set(juz) == set(range(1, 31)) and juz == sorted(juz))
    starts = [keys[i] for i in range(len(rows)) if i == 0 or juz[i] != juz[i - 1]]
    start_pages = [pages[keys.index(k)] for k in starts]
    check("each juz' is one contiguous block (30 starts)", len(starts) == 30)
    notes.append("Official juz' starts (surah:ayah@page): " +
                 ", ".join(f"{s}:{a}@{p}" for (s, a), p in zip(starts, start_pages)))
    differs = [f"juz {i + 1}: official {o[0]}:{o[1]} vs Tanzil {t[0]}:{t[1]}"
               for i, (o, t) in enumerate(zip(starts, JUZ_STARTS_TANZIL)) if o != t]
    notes.append("Differences from the Tanzil-style list (official Madinah Mushaf metadata kept as authoritative): " +
                 ("; ".join(differs) if differs else "none"))
    check("line_start/line_end within 1…15 and ordered",
          all(1 <= r["line_start"] <= r["line_end"] <= 15 for r in rows))

    names = {}
    for r in rows:
        names.setdefault(r["sura_no"], set()).add(r["sura_name_ar"])
    check("one Arabic surah name per surah", all(len(v) == 1 for v in names.values()) and len(names) == 114)

    bad_marks = []
    for r in rows:
        text = r["aya_text_unicode"]
        number = "".join(ARABIC_INDIC[int(d)] for d in str(r["aya_no"]))
        if not text.rstrip().endswith(END_MARK + number):
            bad_marks.append(f'{r["sura_no"]}:{r["aya_no"]}')
    check("each ayah ends with U+06DD followed by its own number (Arabic-Indic)", not bad_marks, ", ".join(bad_marks[:10]))

    scalars = {}
    problems = []
    format_chars = {}
    for r in rows:
        for field in ("aya_text_unicode", "aya_text_emlaey"):
            for ch in r[field]:
                cat = unicodedata.category(ch)
                scalars[f"U+{ord(ch):04X}"] = unicodedata.name(ch, cat)
                # Cc control, Cs surrogate, Co private use, Cn unassigned, or U+FFFD are real defects.
                # Cf (format) characters are legitimate (U+06DD end of ayah, bidi marks) and are inventoried.
                if ch == "�" or cat in ("Cc", "Cs", "Co", "Cn"):
                    problems.append(f'{r["sura_no"]}:{r["aya_no"]} {field} U+{ord(ch):04X}')
                elif cat == "Cf":
                    entry = format_chars.setdefault((field, f"U+{ord(ch):04X}"), [])
                    entry.append(f'{r["sura_no"]}:{r["aya_no"]}')
    check("no replacement, control, private-use or unassigned characters", not problems, ", ".join(problems[:10]))
    latin = sorted(k for k in scalars if int(k[2:], 16) < 0x80 and k != "U+0020")
    check("no Latin letters, ASCII digits or punctuation inside Quran text", not latin, ", ".join(latin))
    check("end-of-ayah mark U+06DD occurs exactly once per ayah in the display text",
          len(format_chars.get(("aya_text_unicode", "U+06DD"), [])) == len(rows))
    check("display text contains no format characters other than U+06DD",
          all(k[1] == "U+06DD" for k in format_chars if k[0] == "aya_text_unicode"))
    for (field, cp), where in sorted(format_chars.items()):
        if cp != "U+06DD":
            notes.append(f"{cp} ({unicodedata.name(chr(int(cp[2:], 16)), 'format')}) occurs {len(where)}× in {field} only: "
                         f"{', '.join(where)}. Stored unchanged; the search index strips bidi marks.")

    basmala = rows[0]["aya_text_unicode"].split(END_MARK)[0].strip()
    check("1:1 is the Basmala and is the first ayah", rows[0]["aya_text_emlaey"].startswith("بسم الله الرحمن الرحيم"))
    others = [k for k, r in zip(keys, rows) if k[1] == 1 and k[0] != 1 and r["aya_text_unicode"].startswith(basmala)]
    check("Basmala is not stored inside the first ayah of any other surah (headings are presentational)", not others,
          ", ".join(f"{s}:{a}" for s, a in others))
    page_of_2_1 = next(r["page"] for r in rows if (r["sura_no"], r["aya_no"]) == (2, 1))
    check("Surah 2 starts on page 2", page_of_2_1 == 2)

    def comparable(rs):
        return [(r["sura_no"], r["aya_no"], r["page"], r["jozz"], r["line_start"], r["line_end"],
                 r["sura_name_ar"], r["aya_text_unicode"], r["aya_text_emlaey"]) for r in rs]
    check("CSV and JSON exports are identical in every field used", comparable(rows) == comparable(rows_json))

    passed = all(c["result"] == "PASS" for c in checks)
    report = {
        "generated_utc": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "source": {"publisher": "King Fahd Glorious Quran Printing Complex (مجمع الملك فهد لطباعة المصحف الشريف)",
                   "page": "https://qurancomplex.gov.sa/quran-dev/",
                   "archive": Path(args.archive).name, "archive_bytes": len(blob), "archive_sha256": archive_sha,
                   "csv_member": csv_member, "csv_sha256": csv_sha, "json_member": json_member, "json_sha256": json_sha},
        "totals": {"ayahs": len(rows), "surahs": len(names), "pages": len(set(pages)), "juz": len(set(juz)),
                   "distinct_code_points": len(scalars)},
        "text_modified_by_validator": False,
        "result": "PASS" if passed else "FAIL",
        "checks": checks,
        "notes": notes,
        "code_points": dict(sorted(scalars.items())),
    }
    out = Path(args.report_dir)
    out.mkdir(parents=True, exist_ok=True)
    (out / "QURAN_HAFS_VALIDATION_REPORT.json").write_text(json.dumps(report, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    lines = ["# Official Hafs dataset — validation report", "",
             f"Generated {report['generated_utc']} by `progressive/phase-05/tools/validate_official_hafs.py` (reproducible).", "",
             f"- Source: {report['source']['publisher']} — {report['source']['page']}",
             f"- Archive: `{report['source']['archive']}` ({len(blob):,} bytes), SHA-256 `{archive_sha}`",
             f"- CSV `{csv_member}` SHA-256 `{csv_sha}`; JSON `{json_member}` SHA-256 `{json_sha}`",
             f"- Totals: {len(rows)} ayahs · {len(names)} surahs · {len(set(pages))} pages · {len(set(juz))} juz' · {len(scalars)} distinct code points",
             "- Quran text was read only; nothing was normalized, corrected or rewritten.", "",
             f"**Overall: {report['result']}**", "", "| Check | Result | Detail |", "|---|---|---|"]
    lines += [f"| {c['check']} | {c['result']} | {c['detail'][:120]} |" for c in checks]
    lines += ["", "## Notes (informational)", ""] + [f"- {n}" for n in notes]
    (out / "QURAN_HAFS_VALIDATION_REPORT.md").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"{report['result']}: {sum(c['result'] == 'PASS' for c in checks)}/{len(checks)} checks")
    for c in checks:
        if c["result"] == "FAIL":
            print("FAIL", c["check"], c["detail"])
    return 0 if passed else 1


if __name__ == "__main__":
    sys.exit(main())
