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
| Real bundle/team/App Group IDs in project | `project.yml`, entitlements, hygiene gate, `check_release_config.py` | required | required | ✅ P02; P08 re-checked (project, entitlements, storage code, Info.plists, GitHub variables `APPLE_TEAM_ID`/`APP_BUNDLE_ID`). Apple registration of the widget App ID + App Group ⏳ owner (P08 guide) |
| XcodeGen generation on macOS runner | Actions run URL | required | required | ✅ P02: [run 40365283229](https://github.com/saud-ux/waqar/actions/runs/40365283229) (XcodeGen 2.46.0) |
| App + widget simulator build green | Actions run URL, Xcode version | required | required | ✅ P03 CI: Debug simulator + unsigned Release device builds, 0 errors, 0 WAQAR warnings ([run 40371711884](https://github.com/saud-ux/waqar/actions/runs/40371711884)) |
| Swift package tests green on runner | Actions run URL + counts | required | required | ✅ P05: 171/171 across 7 packages on macOS ([run 40406057388](https://github.com/saud-ux/waqar/actions/runs/40406057388); P04: 163) |
| iOS simulator unit + UI tests | xcresult counts | required | required | ✅ P05: 38/38 (25 unit, 13 UI) on iPhone 17 Pro / iOS 26.5; CI enforces ≥171 / ≥38 and 0 failed or skipped |
| 5 tabs, persistence, Arabic RTL tests | simulator tests | required | required | ✅ P04: launch, 5 tabs, gates, deep links, khatma confirm/undo + prayer tracker **across real relaunch**, Arabic-Indic digits, AccessibilityXXXL reachability; 10 real simulator screenshots ([run 40380821966](https://github.com/saud-ux/waqar/actions/runs/40380821966)). Full VoiceOver audit on a device ⏳ P12 |
| Prayer times vs official Saudi tables | comparison table, several cities/dates | required | required | ⏳ P06: 976 official KACST days (8 cities, 4 seasons, Ramadan); Python port 5851/5856 within ±1 min ([report](content/PRAYER_TIMETABLE_COMPARISON.md)); **iOS test pending macOS CI** |
| Manual city (KSA + GCC + international, offline search) + worldwide GPS | tests + dataset licence record | required | required | ⏳ P06 implemented (1683 places, GeoNames CC BY 4.0; GPS zone from the geocoder, or offline from the nearest city only when no time-zone border is nearby; never the device's); **CI pending** |
| Notification scheduling (limit, dedupe, TZ change) | unit + simulator tests | required | required | ⏳ P06 implemented + tests written (real permission, adhan-only default, iqama, last third, iftar); **CI pending**; delivery needs a device |
| 10 widgets build, App Group data sharing | simulator + signing check | required | required | ⏳ P07 implemented (10 configurations, real shared snapshot, place-zone times, deep links); **macOS CI pending**; App Group / widget App ID registration verified (metadata) 2026-10-27 through both App Store profiles, signing ⏳ P09; device check ⏳ |
| Distribution cert + 2 profiles, `ASC_PRIVATE_KEY` | secret names present (values never shown), `inspect_provisioning_profile.py`, then a P09 signed archive | required | required | ⏳ **P08 PREPARATION COMPLETE — OWNER ACTION PENDING**: method chosen (manual `.p12` + 2 App Store profiles in a temporary keychain); 2026-10-27 names check: `ASC_KEY_ID`, `ASC_ISSUER_ID` ✅; `ASC_PRIVATE_KEY`, `APPLE_DISTRIBUTION_P12_BASE64`, `APPLE_DISTRIBUTION_P12_PASSWORD`, `APP_PROVISIONING_PROFILE_BASE64`, `WIDGET_PROVISIONING_PROFILE_BASE64` not added; `testflight` environment = `main` only ✅. **Update 2026-10-27: VERIFIED (metadata)**: existing certificate reused (key matched, expires 2027-10-04), `.p12` built, both profiles `RESULT: OK` with it, all 7 secret names present (owner screenshot). PASS needs the P09 signed archive |
| Privacy manifest + export compliance answer | files + ASC fields | required | required | ⏳ P08: both manifests in config (Apple reason codes; no tracking, no collected data); **in-bundle check pending macOS CI**. Export compliance: exempt, **owner approved 2026-10-27** (X9; key added in P09). App Privacy "Data Not Collected", **owner decision 2026-10-27** ([assessment](content/APP_PRIVACY_ASSESSMENT.md)); entered by the owner in ASC before external testing/release |
| Signed archive / IPA with embedded widget | Actions run + `codesign` verification | required | required | ⏳ P09 |
| Upload processed, available to internal testers | ASC build number | required | required | ⏳ P10 (owner approval needed) |
| Real-device checks (permissions, travel, notifications, widgets) | owner device report | required | required | ⏳ P10/P12 |
| Official Qur'an text imported and verified | checksum, 114/6236/604/30 checks, permission | required if shown | required | ⚠️ P05: KFGQPC Hafs v15.0 bundled; provider checksum matched; validator 18/18; on-device tests; **owner-approved** for internal beta (not a written KFGQPC grant; no verse-by-verse proofreading). Public release: written KFGQPC confirmation recommended |
| Adhkar texts reviewed and licensed | reviewer signoff, rights | 🔒 hidden in beta | required | 🔒 G2: review workflow + gate + counter UI built; 0 of 34 released; no written permission, no reviewer |
| Recitation audio rights per operation | rights records | 🔒 hidden in beta | required if offered | ✅ G3 (D28): 4 reciters stream and download from 433 verified MP3Quran tracks; عمر بن ضياء unavailable (not in the source) |
| Adhan recordings rights | rights records | 🔒 system sound in beta | required if offered | 🔒 G4 |
| City dataset licence/attribution | source record | required | required | ✅ P06: GeoNames CC BY 4.0 (attribution in app) + Wikidata CC0 ([report](content/CITY_DATASET_REPORT.md)) |
| Privacy policy, App Privacy labels, screenshots, review notes | ASC | — | required | ⏳ P12 checklist |
| Name/trademark check for "وقار" | owner/legal | — | required | ⏳ owner |
