# WAQAR — PHASE 06 COMPLETION REPORT

## A. Status

**PASS** (2026-10-29): merged with Phases 07–08 in PR #6 (`3b354c4`, owner decision D12); macOS CI green on the PR (run 40853261574) and on `phase-08`@0ac6879 (run 40848348645).

Earlier status: ENGINEERING IMPLEMENTED — CI PENDING (`MACOS CI PENDING — ACTIONS QUOTA EXHAUSTED`).

All Phase 06 features are implemented and every applicable Windows check passes. **None of the Swift code has been
compiled or tested yet:** this machine has no Swift toolchain, and GitHub-hosted macOS runs are blocked by the
exhausted Actions quota.

Phase 06 is **not** PASS. That requires a green macOS run: 7 package suites (≥ 208 tests), ≥ 59 iOS unit/UI tests,
Debug + unsigned Release builds, and 0 warnings.

## B. GitHub

| Item | State |
|---|---|
| Base | `main` at `fcf9cd6` (merge of PR #5; Phase 05 verified merged) |
| Branch | `phase-06`, pushed to `origin/phase-06`, clean working tree |
| Commits | `d856ee1` groundwork (official references, comparison, city tool) · `ec7a1da` city dataset (Wikidata Arabic names) · `1d8c472` core + services · `c39ee62` UI, Quran fixes, tests · `fe8294d` LF-only tool output · final docs commit |
| CI runs on `phase-06` | **0** (verified with the API after each push; a push to `phase-06` matches no workflow trigger) |
| Pull Request | **Not opened.** Opening it would start the billable macOS workflow ([CI report](PHASE_06_CI_BILLING_REPORT.md)) |
| `main` | Untouched; no merge, no force-push. (Branch protection is unavailable on the Free plan, decision S3) |

## C. Prayer times

**Engine:**
- Adhan Swift 1.5.0 (pinned) through `WaqarAdhanSwiftAdapter`; no external API.
- Fajr, Sunrise, Dhuhr, Asr, Maghrib and Isha are computed in the **location's IANA zone**.
- Settings cover the method, Asr (standard/Hanafi) and the high-latitude rule.

**Method policy (`WaqarMethodPolicy`):**
- **Umm al-Qura is the default inside Saudi Arabia only.**
- Elsewhere, with no user choice, no times are shown and the user is asked to choose. A regional *suggestion* is
  highlighted but never applied.
- A worldwide default is **not** decided (D10 item 6 is still open). The proposed regional mapping:

| Region | Suggested method |
|---|---|
| UAE | Dubai |
| Kuwait | Kuwait |
| Qatar | Qatar |
| Egypt | Egyptian |
| Pakistan | Karachi |
| Singapore, Malaysia, Indonesia, Brunei | Singapore |
| Turkey | Turkey |
| Iran | Tehran |
| US, Canada, UK | Moonsighting Committee |
| Elsewhere | Muslim World League |

**Official comparison:**
- **References:** 976 city-days of official KACST Umm al-Qura timetables, from the service behind ummulqura.org.sa.
  - Cities: Riyadh, Makkah, Madinah, Jeddah, Dammam, Tabuk, Abha, Hail.
  - Months: January, March (including Ramadan 1447), June and September 2026.
  - Stored raw with SHA-256: [comparison report](../content/PRAYER_TIMETABLE_COMPARISON.md).
- **Finding:** Adhan's default nearest-minute rounding matched 51% exactly. All times were within 2 min, with
  systematic 1-minute offsets: Dhuhr/Maghrib/Isha early, sunrise late.
  - The official tables round prayer entries **up** and sunrise **down**.
  - WAQAR now does the same for Umm al-Qura. This is a precaution (never early); the astronomy is unchanged.
- **Result** (Python port of the same Adhan algorithm, a local cross-check):
  - 86% exact;
  - 5,851 of 5,856 within ±1 min;
  - 5 at −2 min;
  - Fajr/Asr keep a symmetric ±1 spread, which points to the ephemeris rather than the method.
- **Authoritative check:** the iOS test runs the real adapter over the same 976 days. NOT RUN yet.
- **Ramadan:** the official tables use Isha = Maghrib + 120 for all 152 Ramadan days. The adapter applies it for
  Umm al-Qura only, when iOS's Umm al-Qura calendar dates the day in Ramadan. A test compares those dates with the
  official Hijri dates.
- **UI wording:** "محسوبة بطريقة أم القرى؛ وقد تختلف عن جدول تقويم أم القرى الرسمي بدقيقة". No claim of exact equality.

**Edge cases:**
- High latitude: flagged when Fajr or Isha depends on the high-latitude rule, and disclosed in the UI.
- Polar day/night: no times, with an explanation.
- Invalid coordinates: rejected.
- DST, the date line and local midnight: tested in the package.

**Unresolved:**
- The ±1-minute Fajr/Asr residual (ephemeris).
- iOS vs official Ramadan dates: an assertion is in place, pending CI.

## D. Location

**Flow:**
- Home opens first.
- A non-blocking sheet offers: while in use · travel updates (Always) · manual city · not now.
- No prompt appears before a tap. After a denial there are no more prompts; the app offers iOS Settings and manual city.

**Updates:**
- While in use: one city-level fix per foreground, at most every 5 min.
- Always: significant-change monitoring. The app does not promise immediate background updates.
- Manual city: kept while travelling until the user chooses "use my location".

**Time zone:**
- Reverse geocoder first.
- Offline: the nearest bundled city within 75 km, **only if** every listed city within a further 100 km keeps the
  same clock and the phone's own zone does not contradict it (the phone's zone can only veto). Otherwise
  "ambiguous": the user is asked for a city or a connection. The country is left unknown when neighbours span
  several countries, so no country default method is applied by mistake. The name is used only within 15 km.
- Otherwise unavailable. **Never the device's zone.**

**Privacy:**
- One last place, about 1 km precision, no history, no server.

See [LOCATION_PRIVACY_REVIEW.md](../content/LOCATION_PRIVACY_REVIEW.md).

## E. Cities

- **Size:** 1,683 places, 242 countries, 299 IANA zones, 182 KB compact JSON. Indexed in memory at load.
- **Coverage:**
  - Saudi Arabia: 225 places, matching **153** of KACST's 173 official cities/governorates (rules: same-name place
    within 25 km, or within 50 km, or a same-name GeoNames governorate whose point is within 25 km of the official
    point). The 20 unmatched have no such GeoNames feature and are listed in the dataset report.
  - GCC: UAE, Kuwait, Qatar, Bahrain, Oman, with every place that has a recorded population, plus seats.
  - International: all capitals and cities of 500,000+.
- **Licence:**
  - Places: GeoNames, CC BY 4.0, with attribution in the app.
  - 362 Arabic labels: Wikidata, CC0.
  - KACST data was used only to check coverage; none of it is bundled.
- **Arabic names:** 1,393 places have one; 290 show English only, 28 of them Saudi. 8 Saudi names (عنيزة، الخفجي، بارق،
  طريف…) come from Wikidata items that agree on location (≤ 5 km) **and** transliteration. No names were invented;
  owner review is recommended.
- **Search:** offline; Arabic and English; أ/إ/آ/ٱ→ا, ى→ي, ة→ه, harakat, tatweel and bidi marks folded in search keys
  only. Exact > prefix > word > substring. Duplicate names are kept and shown with region, country and coordinates.
- **Time zones:** validated against IANA and against the single zone of KSA and each GCC state. The iOS test also
  checks them with `TimeZone(identifier:)`.
- **Integrity:** the checksum is pinned in `config/WAQAR_CONTENT_SOURCES.json` and checked by the hygiene gate.

See [CITY_DATASET_REPORT.md](../content/CITY_DATASET_REPORT.md).

## F. Notifications

**Permission (F1 fixed):**
- The real `UNUserNotificationCenter` status is re-read at launch and on every return to the app.
- iOS is asked only when it has never asked; after a denial the app links to iOS Settings.

**Defaults (F2 fixed):**
- The first grant enables **adhan only**. Saved choices are never reset. Nothing is enabled before permission.

**Templates:**
- The ten templates are verbatim; the protected files are unchanged (hygiene 15/15).
- D6 Arabic-Indic digits apply only to dynamic values (`١٠ دقائق`, page `٢٩٣`). IDs and keys stay ASCII.
- Unknown city: the approved D5 fallbacks for adhan and iftar.

**Iqama:**
- A real settings screen, per prayer, off until configured.
- Either minutes after the adhan (1–180) or a fixed local time after that day's adhan (≤ 3 h), with today's preview.
- Exact copy, never "حسب إعداداتك".

**Scheduling:**
- Deterministic IDs; ≤ 48 pending (iOS keeps 64); WAQAR-owned requests are replaced as a set.
- A debounced replan after any preference, location, zone, day or permission change, and on relaunch.
- Without permission or without a verified schedule, every pending WAQAR request is removed.

**Last third of the night:**
- Maghrib → the **next day's** Fajr, in absolute time, so DST is handled.
- Never across two places; nothing scheduled when the night can't be verified.

**Iftar:**
- Only on days the user marks as fasting (today/tomorrow). It is never assumed from the calendar.

**Sound:**
- System sound only. The preferred adhan voices stay unavailable until their rights are verified.

See [NOTIFICATION_SCHEDULING_TEST_MATRIX.md](../content/NOTIFICATION_SCHEDULING_TEST_MATRIX.md).

## G. Interface

**Home:**
- City, Hijri date and next prayer with a live `.timer` countdown and entry time.
- The countdown refreshes at each prayer and at local midnight (one wake-up, no polling).
- Honest empty states: no place, method needed, or polar day.

**Prayer:**
- City and settings button; method disclosure; Ramadan and high-latitude notes; real times.
- Sunrise is a time marker only. The tracker records "performed" for the 5 obligatory prayers per local day, with
  correction.

**New screens:**
- City picker.
- Prayer settings: location, method, Asr, high latitude.
- Iqama.
- Notification settings: permission, ten categories, timing, fasting days, sound note.

**More:** links to the settings screens; the permission row.

**Sources:** attribution for GeoNames, Wikidata, Adhan and KACST.

**Phase 05 Quran fixes:**

| Issue | Fix | Status |
|---|---|---|
| 26.1 Status-bar overlap | `WaqarPage`: a zero-height top safe-area inset with an ivory ShapeStyle background covers only the status-bar strip. No extra spacing. | Implemented; screenshot pending CI |
| 26.2 ۝ wrapping alone | Display-only U+2060 WORD JOINER after the space before ۝ (UAX #14 LB11), in the reader and search results. The data and font are untouched. A test over all 6,236 verses checks that removing U+2060 gives back every official scalar in order. | Implemented; device rendering to confirm |
| 26.3 Search alignment | `WaqarRTLTextField` (UIKit): right-aligned, `forceRightToLeft`, whatever the keyboard. Text is never rewritten; the bidi algorithm handles mixed input. Used for Quran and city search. | Implemented; unit + UI tests NOT RUN |

## H. Tests

**Run locally on Windows (all PASS):**

| Check | Result |
|---|---|
| Repository hygiene: 38 protected files, 10 notification texts, secrets, IDs, pinned content incl. the city list | 15/15 |
| Phase 01 preflight | 36/36 |
| Phase 03 preflight | 32/32 |
| Adhkar data check | 34 candidates, 0 released |
| No uncleared Quran DB | PASS |
| Quran importer test | OK |
| research preflight | PASS (notes only) |
| `validate_phase_08.py` with PyYAML 6.0.3 | project YAML valid. **The swiftc parse step was NOT RUN (no swiftc)** |
| Official reference checksums (33 files) and CSV re-derivation | PASS (976 days) |
| Timetable comparison (Python port) | 5,851/5,856 within ±1 min |
| City dataset build: IANA zone validation, GCC zones, coordinates | 1,683 places, 1 excluded (Omani exclave in `Asia/Dubai`) |
| JSON validity, `py_compile` of the tools, `bash -n` of the scripts | PASS |
| Bracket/string balance of the 30 changed Swift files | PASS (a typo guard only, **not a compile**) |

**Not run (need macOS):**
- Swift packages: 171 → **208** (+37, `Phase06CoreTests`).
- iOS unit tests: 25 → **41** (+16).
- UI tests: 13 → **18** (+5).
- Debug and unsigned Release builds; the 0-warning gate.
- CI minimums raised to 208 / 59.

Python validation does **not** substitute for an iOS build.

## I. GitHub Actions usage

- **Blocker:** the quota is exhausted (owner report). Billing usage isn't readable with this token (API 404).
- **Estimate:**
  - one full run ≈ 1 Linux min + **27–32 macOS min**;
  - the realistic need is **3 runs (~60–90 macOS min)**, 1 best case and 5 pessimistic;
  - at the documented $0.062/macOS-min that is ≈ **$1.9 / $5.6 / $8.7**, so a $10 cap would cover the worst case.
- **Cost controls proposed but not applied:**
  - skip CI on draft PRs;
  - ignore reference-data and report paths;
  - on-demand UI tests during fix rounds, with a full suite before merge.

Details: [PHASE_06_CI_BILLING_REPORT.md](PHASE_06_CI_BILLING_REPORT.md).

## J. Preserved assets

- **Quran:**
  - `waqar_hafs.sqlite`, font and licence are unchanged; their checksums are pinned and verified.
  - Quran text is not altered anywhere; the end-mark fix is display-only and tested over all verses.
- **Unchanged:**
  - the 38 protected files (icon, references, notification copy, decisions);
  - the ten widget configurations;
  - the adhkar and audio gates;
  - the five reciters; the two adhan voices (not bundled).
- **Product:** no account, no ads, offline-first.
- **Local data:** the store schema is unchanged; existing reminder choices are kept (same key).
- **Orientation:** unchanged; X15 is still the owner's decision.

## K. Remaining issues

| Severity | Issue | Affects | Resolution |
|---|---|---|---|
| **High** | Swift code not compiled or tested | Everything in Phase 06 | One macOS CI run after the quota reset or a capped budget; fix rounds expected |
| Medium | 290 places (28 Saudi) have no Arabic name in GeoNames or Wikidata | City picker shows English | Owner-reviewed Arabic list; no names invented |
| Medium | 41 of 173 official Saudi governorates have no GeoNames match within 25 km | Manual list coverage | GPS works everywhere; extend with another licensed source if wanted |
| Medium | Worldwide default method not approved (D10-6) | Users outside KSA must pick a method | Owner decision; the proposed mapping is in section C |
| Low | Offline time-zone fallback near international borders | Now refused ("ambiguous") when a different clock is within reach, or the phone's zone disagrees; a residual risk remains only where no listed city exists on the other side within 175 km | Geocoder replaces it online; disclosed |
| Low | ±1-minute Fajr/Asr residual vs official tables | Display | Documented; precautionary rounding applied |
| Low | Background wake-ups and notification delivery are iOS-controlled | Travel, reminders | Device testing |

## L. Phase 07 readiness

**NOT READY.** Phase 06 still needs a green macOS run, then owner review and the merge of its PR. Widgets (Phase 07)
build on the prayer snapshot implemented here, which is still unverified.

## M. Owner actions

1. **CI:** wait for the Actions quota reset, or authorize a capped budget (about $10). Then say so, and I will open
   the Phase 06 PR, which starts the single full run.
2. **Worldwide calculation method:** approve a default or the regional mapping, or keep "user must choose".
3. **Optional:** review the Arabic city names, including the 35 English-only Saudi places.
4. **Still open from earlier phases:** X15 orientation, adhkar rights/reviewer, audio permission.

## N. Hardening round before macOS CI (owner request, quota still exhausted)

| Item | Result |
|---|---|
| Unmatched official Saudi entries | 41 → **20**. Added GeoNames governorates (ADM2) only where their point agrees with the official point within 25 km; same-name places within 50 km; spelling variants within 25 km. Every match is listed in the dataset report's audit table. Nothing invented |
| English-only Saudi names | 35 → **28** of 225. 8 Saudi names were verified from Wikidata items that agree on location (≤ 5 km) **and** transliteration (عنيزة، بارق، طريف، الخفجي، المجاردة، الشملي، الكامل، حقل الشيبة). Raw candidates are cached so the rule can be re-audited |
| Offline time zone near borders | No longer silent. Refused ("ambiguous") when a city keeping another clock is within reach, or when the phone's zone disagrees. The country is left unknown when neighbours span countries. 5 new package tests (Saudi–UAE, Saudi–Kuwait, device veto, Phoenix vs Denver DST) |
| Worldwide method | Unchanged: user-selectable outside KSA; regional suggestions are hints only (tests `testOutsideSaudiArabia…`, `testUserChoiceWins…`) |
| Static review | All changed Swift files read in full. Constructs that can't be confirmed without a compiler were made unambiguous: tuple-element key paths, `try` inside a dictionary literal, a capture list on `@StateObject`, a ternary used as a statement. API use checked against the pinned Adhan 1.5.0 source; search test expectations checked against the real dataset with a Python mirror of the Swift search (10/10) |
| Local checks | All pass. The `swiftc` parse, Swift package tests, iOS tests and builds remain **NOT RUN** (no toolchain; quota exhausted) |
| Counts | Packages 208, iOS 41 unit + 18 UI; CI minimums 208 / 59 |
