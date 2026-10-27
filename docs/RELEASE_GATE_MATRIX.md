# WAQAR — Release gate matrix

Two distinct targets:
- **Internal TestFlight beta (Phase 10):** owner and invited internal testers only. Content gates may stay closed (D9) if the app says so honestly.
- **Public App Store release:** not planned in this delivery. It needs a separate, explicit owner decision.

Legend: ✅ met · ⏳ open · 🔒 gated on content/rights · — not required

| Gate | Evidence required | Internal beta | Public release | Current status (Phase 05) |
|---|---|---|---|---|
| Protected assets unchanged | `scripts/check_repo_hygiene.py` 38/38 disk + index | required | required | ✅ |
| 10 notification texts verbatim | hygiene script 20/20 + Swift tests | required | required | ✅ (static); Swift tests pending P03 |
| No secrets in repo | hygiene secret scan | required | required | ✅ |
| Real bundle/team/App Group IDs in project | `project.yml`, entitlements, hygiene gate | required | required | ✅ P02 (Apple registration of widget ID + App Group still ⏳ P07/P08) |
| XcodeGen generation on macOS runner | Actions run URL | required | required | ✅ P02: [run 40365283229](https://github.com/saud-ux/waqar/actions/runs/40365283229) (XcodeGen 2.46.0) |
| App + widget simulator build green | Actions run URL, Xcode version | required | required | ✅ P03 CI: Debug simulator + unsigned Release device builds, 0 errors, 0 WAQAR warnings ([run 40371711884](https://github.com/saud-ux/waqar/actions/runs/40371711884)) |
| Swift package tests green on runner | Actions run URL + counts | required | required | ✅ P05: 171/171 across 7 packages on macOS ([run 40406057388](https://github.com/saud-ux/waqar/actions/runs/40406057388); P04: 163) |
| iOS simulator unit + UI tests | xcresult counts | required | required | ✅ P05: 38/38 (25 unit, 13 UI) on iPhone 17 Pro / iOS 26.5; CI enforces ≥171 / ≥38 and 0 failed or skipped |
| 5 tabs, persistence, Arabic RTL tests | simulator tests | required | required | ✅ P04: launch, 5 tabs, gates, deep links, khatma confirm/undo + prayer tracker **across real relaunch**, Arabic-Indic digits, AccessibilityXXXL reachability; 10 real simulator screenshots ([run 40380821966](https://github.com/saud-ux/waqar/actions/runs/40380821966)). Full VoiceOver audit on a device ⏳ P12 |
| Prayer times vs official Saudi tables | comparison table, several cities/dates | required | required | ⏳ P06: 976 official KACST days (8 cities, 4 seasons, Ramadan); Python port 5851/5856 within ±1 min ([report](content/PRAYER_TIMETABLE_COMPARISON.md)); **iOS test pending macOS CI** |
| Manual city (KSA + GCC + international, offline search) + worldwide GPS | tests + dataset licence record | required | required | ⏳ P06 implemented (1683 places, GeoNames CC BY 4.0; GPS zone from the geocoder, or offline from the nearest city only when no time-zone border is nearby; never the device's); **CI pending** |
| Notification scheduling (limit, dedupe, TZ change) | unit + simulator tests | required | required | ⏳ P06 implemented + tests written (real permission, adhan-only default, iqama, last third, iftar); **CI pending**; delivery needs a device |
| 10 widgets build, App Group data sharing | simulator + signing check | required | required | ⏳ P07 implemented (10 configurations, real shared snapshot, place-zone times, deep links); **macOS CI pending**; App Group / widget App ID registration and signing ⏳ P08; device check ⏳ |
| Distribution cert + 2 profiles, `ASC_PRIVATE_KEY` | secret names present (values never shown) | required | required | ⏳ P08 |
| Privacy manifest + export compliance answer | files + ASC fields | required | required | ⏳ P08–P10 |
| Signed archive / IPA with embedded widget | Actions run + `codesign` verification | required | required | ⏳ P09 |
| Upload processed, available to internal testers | ASC build number | required | required | ⏳ P10 (owner approval needed) |
| Real-device checks (permissions, travel, notifications, widgets) | owner device report | required | required | ⏳ P10/P12 |
| Official Qur'an text imported and verified | checksum, 114/6236/604/30 checks, permission | required if shown | required | ⚠️ P05: KFGQPC Hafs v15.0 bundled; provider checksum matched; validator 18/18; on-device tests; **owner-approved** for internal beta (not a written KFGQPC grant; no verse-by-verse proofreading). Public release: written KFGQPC confirmation recommended |
| Adhkar texts reviewed and licensed | reviewer signoff, rights | 🔒 hidden in beta | required | 🔒 G2: review workflow + gate + counter UI built; 0 of 34 released; no written permission, no reviewer |
| Recitation audio rights per operation | rights records | 🔒 hidden in beta | required if offered | 🔒 G3: 5 reciters listed from MP3Quran metadata; grant-gated player built; registry empty (owner decision) |
| Adhan recordings rights | rights records | 🔒 system sound in beta | required if offered | 🔒 G4 |
| City dataset licence/attribution | source record | required | required | ✅ P06: GeoNames CC BY 4.0 (attribution in app) + Wikidata CC0 ([report](content/CITY_DATASET_REPORT.md)) |
| Privacy policy, App Privacy labels, screenshots, review notes | ASC | — | required | ⏳ P12 checklist |
| Name/trademark check for "وقار" | owner/legal | — | required | ⏳ owner |
