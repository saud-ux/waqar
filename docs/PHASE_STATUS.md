# WAQAR — Phase status dashboard

The single authoritative status table for the GitHub → Actions → TestFlight plan. The older `docs/PROGRESS.md` covers the earlier package-building phases and stays unchanged.

| Phase | Name | Status | Report | Updated |
|---|---|---|---|---|
| 00 | Forensic inventory & requirements freeze | PASS: inventory, asset baseline, live GitHub verification, owner decisions D1–D10 | [PHASE_00_REPORT](phases/PHASE_00_REPORT.md) | 2026-10-26 |
| 01 | Private GitHub repo & structure | PASS: repo hygiene, GCM-only auth, byte-exact protected files, docs foundation; merged (PR #1) | [PHASE_01_REPORT](phases/PHASE_01_REPORT.md) | 2026-10-26 |
| 02 | Deterministic XcodeGen project | PASS: XcodeGen generation + unsigned simulator build succeeded on macos-26 / Xcode 26.6; merged (PR #2) | [PHASE_02_REPORT](phases/PHASE_02_REPORT.md) | 2026-10-26 |
| 03 | GitHub Actions iOS CI | PASS: `ios-ci.yml`; 156/156 package tests, 14/14 simulator tests, Debug + unsigned Release builds, 0 warnings; merged (PR #3) | [PHASE_03_REPORT](phases/PHASE_03_REPORT.md) | 2026-10-26 |
| 04 | Five screens & local state | PASS: approved-layout screens, khatma undo, Arabic-Indic digits, accessibility; 163/163 package + 20/20 simulator tests incl. relaunch persistence; merged (PR #4) | [PHASE_04_REPORT](phases/PHASE_04_REPORT.md) | 2026-10-26 |
| 05 | Official Quran, adhkar verification, recitations | ENGINEERING PASS: official KFGQPC Hafs v15.0 (validated 18/18, owner-approved) with reader, index, search, bookmarks, resume; adhkar review gate (0 released); 5 reciters, gated player (playback off by owner decision); 171/171 package + 38/38 simulator tests, Debug + Release, 0 warnings. CONTENT RELEASE GATE: PARTIAL. Merged (PR #5) | [PHASE_05_REPORT](phases/PHASE_05_REPORT.md) | 2026-10-27 |
| 06 | Prayer, location, reminders | **ENGINEERING IMPLEMENTED — CI PENDING** (MACOS CI PENDING — ACTIONS QUOTA EXHAUSTED): Umm al-Qura validated against 976 official KACST days (Python port of the same algorithm: 5851/5856 within ±1 min), offline city list (1683 places, 153/173 official Saudi entries, GeoNames CC BY 4.0), GPS time zones never from the device, iqama, real notification permission, adhan-only default, Quran UI fixes. Branch `phase-06` pushed; PR not opened (it would start billable CI) | [PHASE_06_REPORT](phases/PHASE_06_REPORT.md) | 2026-10-27 |
| 07 | Widgets, App Groups, deep links | **ENGINEERING IMPLEMENTED — CI PENDING** (actions quota exhausted). Stacked on `phase-06` (branch `phase-07`): ten widgets on real shared data (schema 2, same key), prayer-boundary timelines, place-zone times, adhkar gate, validated `waqar://` routes incl. reader pages; +12 package / +4 unit / +1 UI tests; no PR, not merged | [PHASE_07_REPORT](phases/PHASE_07_REPORT.md) | 2026-10-27 |
| 08 | Apple provisioning prerequisites | **OWNER STEPS DONE — SIGNING VERIFIED (metadata); MACOS CI PENDING**. Stacked on `phase-07` (branch `phase-08`): privacy manifests for app and widget (Apple reason codes), non-secret release-config check (40/40 incl. GitHub names), offline profile inspector, signing method (manual `.p12` + two App Store profiles), English and Arabic owner guides, App Privacy draft and export-compliance recommendation. 2026-10-27: existing Apple Distribution certificate reused (key matched, expires 2027-10-04); `.p12` built; both App Store profiles `RESULT: OK` with that certificate (which also confirms both App IDs and the App Group); all 7 secret names present; owner decisions: export compliance exempt, App Privacy "Data Not Collected". Still needed: macOS CI for the config changes and a Phase 09 signed archive. Not PASS | [PHASE_08_REPORT](phases/PHASE_08_REPORT.md) | 2026-10-27 |
| 09 | Signed archive & IPA | NOT STARTED | — | — |
| 10 | First manual TestFlight upload | NOT STARTED | — | — |
| 11 | Auto-deploy on main | NOT STARTED | — | — |
| 12 | Beta hardening & handoff | NOT STARTED | — | — |

- Protected-asset baseline: `docs/ASSET_BASELINE_SHA256.json` (38 files). Verify with `python -X utf8 scripts/check_repo_hygiene.py`.
- Open defects and gaps: [KNOWN_ISSUES.md](KNOWN_ISSUES.md). Release gates: [RELEASE_GATE_MATRIX.md](RELEASE_GATE_MATRIX.md).
