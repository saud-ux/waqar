# Official Hafs dataset — validation report

Generated 2026-10-26T19:32:48+00:00 by `progressive/phase-05/tools/validate_official_hafs.py` (reproducible).

- Source: King Fahd Glorious Quran Printing Complex (مجمع الملك فهد لطباعة المصحف الشريف) — https://qurancomplex.gov.sa/quran-dev/
- Archive: `kfgqpc_hafs_v30.zip` (10,155,774 bytes), SHA-256 `227e6b1564d980f2bd09c2c35ebfb0330ac268c79a7c247cd1ab665bc635f245`
- CSV `kfgqpc_hafs_v30-data/kfgqpc_hafs_v30.csv` SHA-256 `643328c79405d5b888fc622dbbc9bf19a36770c7c8628f4ca4c1bf8ad54fafe9`; JSON `kfgqpc_hafs_v30-data/kfgqpc_hafs_v30.json` SHA-256 `d7adf8aeeef5a7b6798060706a55735dffbcdb542b290a3907bd9f70c498f4d3`
- Totals: 6236 ayahs · 114 surahs · 604 pages · 30 juz' · 86 distinct code points
- Quran text was read only; nothing was normalized, corrected or rewritten.

**Overall: PASS**

| Check | Result | Detail |
|---|---|---|
| archive SHA-256 equals the value published on the official page | PASS | 227e6b1564d980f2bd09c2c35ebfb0330ac268c79a7c247cd1ab665bc635f245 |
| 6,236 ayahs, no missing or duplicate (surah, ayah) keys, canonical order | PASS | 6236 rows, 6236 unique keys |
| 114 surahs | PASS |  |
| every surah has the canonical ayah count | PASS |  |
| 604 pages, each present, nondecreasing, first 1 and last 604 | PASS |  |
| 30 juz', each present and nondecreasing | PASS |  |
| each juz' is one contiguous block (30 starts) | PASS |  |
| line_start/line_end within 1…15 and ordered | PASS |  |
| one Arabic surah name per surah | PASS |  |
| each ayah ends with U+06DD followed by its own number (Arabic-Indic) | PASS |  |
| no replacement, control, private-use or unassigned characters | PASS |  |
| no Latin letters, ASCII digits or punctuation inside Quran text | PASS |  |
| end-of-ayah mark U+06DD occurs exactly once per ayah in the display text | PASS |  |
| display text contains no format characters other than U+06DD | PASS |  |
| 1:1 is the Basmala and is the first ayah | PASS |  |
| Basmala is not stored inside the first ayah of any other surah (headings are presentational) | PASS |  |
| Surah 2 starts on page 2 | PASS |  |
| CSV and JSON exports are identical in every field used | PASS |  |

## Notes (informational)

- Official juz' starts (surah:ayah@page): 1:1@1, 2:142@22, 2:253@42, 3:92@62, 4:24@82, 4:148@102, 5:82@121, 6:111@142, 7:88@162, 8:41@182, 9:94@202, 11:6@222, 12:53@242, 15:1@262, 17:1@282, 18:75@302, 21:1@322, 23:1@342, 25:21@362, 27:60@382, 29:45@401, 33:31@422, 36:21@441, 39:32@462, 41:47@482, 46:1@502, 51:31@522, 58:1@542, 67:1@562, 78:1@582
- Differences from the Tanzil-style list (official Madinah Mushaf metadata kept as authoritative): juz 4: official 3:92 vs Tanzil 3:93; juz 11: official 9:94 vs Tanzil 9:93; juz 20: official 27:60 vs Tanzil 27:56; juz 21: official 29:45 vs Tanzil 29:46; juz 23: official 36:21 vs Tanzil 36:28
- U+200E (LEFT-TO-RIGHT MARK) occurs 5× in aya_text_emlaey only: 17:2, 19:31, 21:112, 69:27, 77:26. Stored unchanged; the search index strips bidi marks.
