# WAQAR — PHASE 05 REPORT

**PHASE 05 ENGINEERING: PASS**
**PRODUCTION CONTENT RELEASE GATE: PARTIAL.** The Quran is cleared for internal beta by owner approval. Adhkar and recitation audio are **BLOCKED** pending rights and review.

- **Branch:** `phase-05`, from `main@abdbcf7` (after the PR #4 merge), PR into `main`. Not merged; the owner merges.
- **Pull request:** https://github.com/saud-ux/waqar/pull/5
- **CI evidence (authoritative):** https://github.com/saud-ux/waqar/actions/runs/40406057388, commit `df077cb`
- **Date:** 2026-10-26/27

## A. CI runs in this phase

| Run | Commit | Result | What it found |
|---|---|---|---|
| [40393311698](https://github.com/saud-ux/waqar/actions/runs/40393311698) | `6365f41` | ❌ | 170/170 package tests passed. WaqarTests failed to **link** for the iOS Simulator: pkg-config resolved SQLite to Homebrew's macOS dylib |
| [40395144950](https://github.com/saud-ux/waqar/actions/runs/40395144950) | `91c8b45` | ❌ | 36/38 iOS tests. Two defects in **test code**: Character-level search for U+06DD, and an NSPredicate against a bidi-isolated label |
| [40399283817](https://github.com/saud-ux/waqar/actions/runs/40399283817) | `a466af6` | ❌ | 37/38. The strengthened Basmala test found a **real app bug**: the reader's Basmala heading still contained 1:1's end-of-ayah mark and number |
| [40402709754](https://github.com/saud-ux/waqar/actions/runs/40402709754) | `7ec371f` | ✅ | 170 + 38 green. Screenshot review found "٧ آية" (wrong agreement) in the surah index |
| [40406057388](https://github.com/saud-ux/waqar/actions/runs/40406057388) | `df077cb` | ✅ **final** | see section F |

## B. Commits

| Commit | Summary |
|---|---|
| `e9c4450` | Official KFGQPC Hafs v15.0 pipeline: reproducible validator (18/18), import with owner rights approval, juz/surah index API, search normalization for bidi marks, adhkar review statuses and six-section mapping, truthful progress percentage, research records |
| `6365f41` | Bundled DB + font + licence. Reader, index, search, bookmarks, resume. Adhkar gate UI. Reciters + gated player. Sources page. UI fixes. Content manifest + hygiene checks. 13 iOS unit + 5 UI tests. CI minimums 170/38, clean status bar |
| `91c8b45` | WaqarQuranCore links the SDK's SQLite3 on Apple platforms (CSQLite is Linux-only) |
| `a466af6` | Test fixes: U+06DD is checked as a Unicode scalar; the page-label wait strips bidi marks |
| `7ec371f` | App fix: the Basmala heading is cut at the U+06DD scalar |
| `df077cb` | `WaqarArabic.ayahs()` + test; surah index uses correct agreement; package minimum 171 |
| (docs commit, `[skip ci]`) | This report, content sources report, README / KNOWN_ISSUES / PHASE_STATUS / RELEASE_GATE_MATRIX, 15 screenshots |

## C. Official Quran (KFGQPC Hafs v15.0)

**Source:**
- <https://qurancomplex.gov.sa/quran-dev/>, the "الخط الحاسوبي يونيكود (رواية حفص)" dataset.
- Archive SHA-256 `227e6b15…c635f245`, identical to the checksum the provider publishes.
- Full record: [CONTENT_SOURCES_REPORT.md](../content/CONTENT_SOURCES_REPORT.md).

**Validation:**
- `progressive/phase-05/tools/validate_official_hafs.py` reports **PASS 18/18** ([QURAN_HAFS_VALIDATION_REPORT.md](../content/QURAN_HAFS_VALIDATION_REPORT.md)). It checks:
  - 6236 ayahs in canonical order;
  - 114 surahs with correct per-surah counts;
  - 604 pages and 30 contiguous juz';
  - one U+06DD end mark plus the ayah number in each ayah;
  - no control, private-use or unassigned characters;
  - CSV identical to JSON.
- The official juz' boundaries differ from Tanzil's at 5 places (e.g. juz' 4 starts at 3:92, page 62). The official data is used.

**Rights:**
- The owner approved bundling the exact text and font and accepted the font EULA on 2026-10-26: `progressive/phase-05/data/RIGHTS_APPROVAL_KFGQPC_HAFS_v15.json`.
- This is an owner approval, **not** a separate written grant from KFGQPC.
- **No verse-by-verse human proofreading** was done. The text is byte-identical to the official file.

**Bundled content:**

| File | SHA-256 | Notes |
|---|---|---|
| `waqar_hafs.sqlite` | `0a1c9bbe…77399d34` | Read-only DB, provenance `VERIFIED_IMPORT_RIGHTS_REVIEWED` |
| `kfgqpc_hafs_v30.ttf` | `9ccd8232…` | Official font, registered via `UIAppFonts` |
| `KFGQPC_FONT_LICENSE.txt` | `c8ef88fc…` | Verbatim EULA |

- The hashes are pinned in `config/WAQAR_CONTENT_SOURCES.json` and verified by the hygiene gate (15/15).
- `.gitattributes` stores `App/Resources/**` byte-exact.

**App:**
- **Quran tab:** source card, resume line, surah/juz' index tiles, offline search, bookmarks, khatma, recitations link.
- **Reader:**
  - text verse by verse in the official font, grouped by Mushaf page;
  - surah heading, and a Basmala heading taken from the official 1:1 text, except before surahs 1 and 9;
  - page and juz' label, previous/next;
  - long-press to save the position or add a bookmark, plus a toolbar bookmark;
  - khatma confirm/undo for the page.
  - The reader says it is a verse-by-verse view, **not a facsimile of the printed Madinah page layout**.
- **Search:**
  - a separate normalized index (diacritics, tatweel, annotation marks, bidi marks, hamza-alef folding);
  - results always show the original text, with surah, ayah and page.
- **Display text is never modified.** The Basmala heading is the unmodified scalar prefix of 1:1 up to U+06DD. A test proves it is a prefix of the official string.

## D. Adhkar (حصن المسلم): gated

- There are 34 candidates in 18 source chapters. Each maps to exactly one of the 6 approved sections (tested).
- The **review workflow** is `WaqarAdhkarReviewStatus`: candidate → source_verified → rights_cleared → scholar_reviewed → approved_for_release, or rejected.
  - The status is derived **only** from recorded fields: reviewer name and date, an https rights evidence URL, `publishApproved`.
  - Automated checks never advance it.
- **Reviewer report:** [ADHKAR_REVIEW_REPORT.md](../content/ADHKAR_REVIEW_REPORT.md), generated by `progressive/phase-04/tools/adhkar_review_report.py`.
- **App:**
  - It shows only `releasedItems` (`mayPublish`).
  - **Today 0 are released**, so every section shows its candidate count and "بانتظار الاعتماد".
  - The approved-only dhikr card and the persistent morning/evening counter are wired: capped at the approved count, daily reset, history kept. A synthetic on-device test covers the counter. The card will render only approved items.

## E. Recitations: metadata only, playback disabled

- **Reciters:** five owner-approved reciters, resolved from a bundled MP3Quran metadata snapshot (2026-10-26):

| Reciter | Surahs in source |
|---|---|
| ياسر الدوسري | 114 |
| عمر بن ضياء | **not in the catalog**, shown as unavailable and never substituted |
| هزاع البلوشي | 91 (23 missing surahs are not offered) |
| ماهر المعيقلي | 114 (Hafs murattal, moshaf 102) |
| عبدالله البعيجان | 114 |

- **Player:** `WaqarRecitationPlayer` with an AVPlayer transport.
  - States: loading, buffering, playing, paused, finished, failed, plus retry.
  - A track change cancels the previous track.
  - It pauses on interruption and on route change.
  - It requires a `VerifiedAudioGrant` (exact URL, https, scope, evidence, reviewer, expiry, release flag) **before** an `AVPlayerItem` exists.
  - It is tested with a fake transport and a synthetic grant.
- **Owner decision: playback and downloads stay disabled.**
  - `WaqarAudioGrantRegistry.grants` is empty.
  - Play buttons are disabled and labelled "بانتظار إذن البث".
  - No audio is bundled and no background-audio mode is declared.

## F. Tests: final run [40406057388](https://github.com/saud-ux/waqar/actions/runs/40406057388) (Xcode 26.6, iPhone 17 Pro / iOS 26.5)

| Suite | Count | Result |
|---|---|---|
| Swift packages (7) | **171**: phase-02 17, phase-03 28, phase-04 19, phase-05 8, phase-06 43, phase-07 37, presentation 19 | 0 failures |
| iOS unit (WaqarTests) | **25** | 0 failed, 0 skipped |
| iOS UI (WaqarUITests) | **13** | 0 failed, 0 skipped |
| Debug simulator build + tests | — | TEST SUCCEEDED |
| Release build, generic iOS, unsigned | — | BUILD SUCCEEDED |
| Compiler warnings in WAQAR sources | **0** | gate enforced |

CI now fails below 171 package tests or 38 iOS tests, or on any failed or skipped test.

**New in Phase 05:**

- **Packages (+8):**
  - phase-04 (+4): six-section mapping, review status from recorded fields only, released-items gate, no unmapped categories.
  - phase-05 (+2): surah index and juz' starts come from the data; search ignores bidi marks only.
  - presentation (+2): truthful khatma percent, ayah-count agreement.
- **iOS unit (+13):**
  - official DB opens through the publication gate (114/6236/30/604);
  - official juz' boundary 3:92 at page 62;
  - verse text unmodified, with the end mark checked as a scalar;
  - Basmala = official 1:1 prefix, 19 letters, no end mark; headings omitted before surahs 1 and 9;
  - search returns the original text;
  - a missing DB keeps the reader gated;
  - five reciters from the real snapshot, no substitution, missing surahs not offered;
  - no adhkar released in any section;
  - the counter caps, resets at the local day and persists;
  - 5 player tests: empty registry, download-only grant, insecure URL, full lifecycle, track switch + retry.
- **UI (+5):**
  - reader index → page 2 → next → page 3 → saved → **relaunch** → resume opens page 3;
  - bookmark add and delete;
  - offline search finds 1:2;
  - five reciters listed with no playable audio;
  - **bottom content scrolls clear of the tab bar on all five tabs**.

## G. UI fixes requested from the Phase 04 review

| Item | Fix | Evidence |
|---|---|---|
| Bottom safe area / tab-bar overlap | Every tab's last control scrolls fully above the tab bar | `testBottomContentScrollsClearOfTheTabBar` |
| AX XXXL Home header | The header stops growing at `accessibility1`, so the date wraps inside it; body content still scales | screenshot 07 |
| Khatma percentage | `progressPercent`: 0 → "٠٪", under 1% → "أقل من ١٪", otherwise floor, capped at 99% until complete | package test, screenshot 06 |
| Prayer-times shortcut icon | `clock.fill` | screenshot 01 |
| Clean screenshots | CI boots the simulator and fixes the status bar (9:41, full battery, Wi-Fi) | all 15 screenshots |

## H. Screenshots (real simulator output from the final run)

All 15 are in `docs/phases/phase-05-screenshots/`:

- **00–09:** the five tabs, the location choice, khatma confirmed, AX XXXL.
- **New:**
  - 10 surah index
  - 11 reader page 2 (al-Baqarah heading, Basmala, official font)
  - 12 bookmark listed
  - 13 search results
  - 14 reciters

Visual observations, all minor and not fixed in this phase:

1. **Status bar:** when a tab is scrolled, content shows under the status bar (screenshot 06).
2. **End-of-ayah mark alone on a line:** in a narrow line, the mark and its number (one glyph cluster) can wrap onto their own line (screenshot 11, ayah 2).
3. **Search field alignment:** on the English simulator keyboard, typed Arabic sits at the left of the field (screenshot 13).

## I. Integrity and security

- Hygiene gate passes 15/15:
  - the 38 protected files are unchanged;
  - the 10 notification texts are verbatim;
  - no secrets;
  - bundled content checksums, DB counts and provenance are pinned.
- No secret values were printed or committed. GCM-only authentication is unchanged.
- Orientation was **not** changed (X15 is still an owner decision).
- The icon, notification wording, reciter choices and adhan choices are unchanged.
- No paid service, no TestFlight upload. PR #5 is not merged.

## J. Production content release gate

| Content | Engineering | Release |
|---|---|---|
| Quran text + font | ✅ | ⚠️ **Internal beta**, by owner approval. Before public release, get KFGQPC's written confirmation (recommended). |
| Adhkar | ✅ gate + UI + counter | ❌ **BLOCKED**: needs written reproduction permission and a named qualified reviewer per item |
| Recitation audio | ✅ player + grant gate | ❌ **BLOCKED**: needs written permission per scope (stream / download) |
| Adhan audio | — | ❌ none chosen; system sound only (Phase 06) |

## K. Owner actions and pending decisions

1. **Orientation (X15):** portrait-only, or keep portrait + landscape? Not changed.
2. **Adhkar:** obtain written reproduction permission for Hisn al-Muslim, and appoint a qualified reviewer.
3. **Audio:** obtain written permission from MP3Quran.net and/or the reciters' rights holders, naming the scopes.
4. **KFGQPC:** optional written confirmation before any public release.
5. **Review and merge PR #5.** Phase 06 starts only on your instruction.
