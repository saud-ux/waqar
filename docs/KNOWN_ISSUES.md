# WAQAR — Known issues and gaps

Consolidated from the Phase 00 forensic inventory (`docs/phases/PHASE_00_REPORT.md`) and Phase 01. Each item names the phase that fixes it. Status: **Open**, **Fixed** (with commit), or **Gated** (waiting on content or rights).

## A. XcodeGen / Xcode project (`progressive/phase-08/WaqarXcodeStarter/project.yml`)

| # | Issue | Evidence | Fix in | Status |
|---|---|---|---|---|
| X1 | Both targets list source path `Shared`, which does not exist, so XcodeGen spec validation is expected to fail | `ls Shared` → not found | P02 | Open |
| X2 | `SWIFT_VERSION: 5.9` is not a value Xcode accepts (valid: 4, 4.2, 5, 6) | static reading | P02 | Open (verify on runner) |
| X3 | Placeholder bundle IDs: `bundleIdPrefix: com.example`, `com.example.waqar`, `com.example.waqar.widgets` | `scripts/check_repo_hygiene.py` INFO | P02 → `com.saudux.waqar`, `com.saudux.waqar.widgets` | Open |
| X4 | `DEVELOPMENT_TEAM: ''` (empty) | same | P02 (from `vars.APPLE_TEAM_ID` in CI) | Open |
| X5 | App Group placeholder `group.com.example.waqar` (`WaqarPresentationModels.swift:67`); no `.entitlements` files for app or widget | same | P07 → `group.com.saudux.waqar` | Open |
| X6 | XcodeGen `info:` regenerates `App/Info.plist`; `CFBundleDevelopmentRegion=ar` exists only in the checked-in plist and would be lost | static reading | P02 (move into `project.yml`) | Open |
| X7 | No `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` | static reading | P02 / P09 (monotonic build number) | Open |
| X8 | No `PrivacyInfo.xcprivacy` for app or widget, though both use `UserDefaults` (a required-reason API) | file search | before P10 | Open |
| X9 | `ITSAppUsesNonExemptEncryption` not declared | Info.plist keys | P08 (decide from actual crypto use) | Open |
| X10 | The project has never been generated or compiled. All SwiftUI/WidgetKit code has only been syntax-parsed (on Linux, by the package author) | Phase 08 package notes | P02/P03 | Open |
| X11 | Three iOS adapters are duplicated byte-for-byte in `phase-07/iOS/` and `WaqarXcodeStarter/App/Services/` | `cmp` | P02 (choose one canonical copy) | Open |
| X12 | Remote package `Adhan` `from: 1.5.0` requires swift-tools 6.0 (Xcode 16+); fine with the planned Xcode 26 | tag + manifest checked | P02 (pin via Package.resolved) | Info |

## B. App behavior gaps (code reading; to be confirmed by tests)

| # | Issue | Fix in | Status |
|---|---|---|---|
| F1 | `notificationPermissionGranted` resets to `false` each launch, so notifications are not rescheduled after relaunch until the user taps again | P06 | Open |
| F2 | Approved default "after consent, adhan category only" is not applied (enabled kinds start empty) | P06 | Open |
| F3 | No manual city selection; the first-launch sheet lacks "اختيار المدينة يدويًا". The requirement is now D10 (KSA + GCC + major international cities, offline search, worldwide GPS) | P06 | Open |
| F4 | Khatma confirmation cannot be undone (store has confirm only) | P04 | Open |
| F5 | No iqama settings UI, so iqama never schedules (planner supports it) | P06 | Open |
| F6 | Notification numbers print Western digits; owner chose Arabic-Indic (D6) | P04/P06 | Open |
| F7 | Unknown-city fallback texts approved (D5) but not yet in config or tests | P06 | Open |
| F8 | Packages 03/04/05/06 (audio catalog, adhkar, Qur'an store, playback) are not linked into the app | P05 | Open |
| F9 | Dark mode forced off (`.preferredColorScheme(.light)`). Accepted for the first beta (D8) | later | Accepted |
| F10 | Qibla compass/map, Hijri calendar, Ramadan guide, nearby mosques are not implemented | P04–P07 / later | Open |
| F11 | Home skyline is a procedural placeholder; compare against `references/02_HOME_LAYOUT_*` | P04 | Open |
| F12 | Some fixed small font sizes in the Home prayer strip (Dynamic Type) | P04 | Open |
| F13 | Umm al-Qura results not yet compared with published official Saudi timetables | P06 | Open |
| F14 | No reader UI yet sets last position or bookmarks (state layer exists) | P04/P05 | Open |

## C. Content and rights gates (honest gated beta, D9)

| # | Gate | Status |
|---|---|---|
| G1 | Official KFGQPC Hafs dataset (114 surahs / 6,236 ayahs / 604 pages / 30 juz), checksum and permission | Gated (importer ready; 0 verses bundled) |
| G2 | Hisn al-Muslim adhkar: 34 candidates / 18 categories, 0 released; scholar review and rights pending | Gated |
| G3 | Reciter audio (MP3Quran): per-operation rights (stream/download/bundle); API IDs intentionally unset | Gated |
| G4 | Adhan recordings (القطامي، الدوسري): no audio bundled; system sound only | Gated |
| G5 | City dataset licence and attribution (D10) | Open (P06) |

## D. Windows environment limitations

| # | Limitation | Consequence | Mitigation |
|---|---|---|---|
| W1 | No Swift toolchain on the owner PC | The 152 XCTest cases across 7 packages cannot run locally; they are **not** claimed as passing | Run on GitHub runner (P03) |
| W2 | No Xcode/XcodeGen on Windows (impossible) | No app/widget build, simulator or archive locally | macOS runner (P02+) |
| W3 | Python's default encoding is cp1252 | Two package tools crashed on Arabic text | **Fixed** in Phase 01 (explicit UTF-8) |
| W4 | `validate_phase_08.py` needs PyYAML, `swiftc`, and a `/mnt/data/...` ZIP from the original Linux sandbox | Cannot pass on Windows | Run on runner (P02/P03); asset hashing replaced by `scripts/check_repo_hygiene.py` |
| W5 | Git `core.autocrlf=true` rewrote CRLF CSVs to LF in the initial commit, so the approved notification CSV no longer matched its baseline | **Fixed** in Phase 01 (`.gitattributes` `*.csv -text`; bytes restored) |
| W6 | The repository lives inside a Dropbox folder; syncing `.git` while git runs can corrupt it | Avoid editing from two machines at once; consider moving the clone outside Dropbox later | Owner choice |
| W7 | Python in this MSYS2 install has no CA bundle for `urllib` HTTPS | `fetch_live_catalog.py` may fail on TLS locally | Use `curl` or run it on CI later |

## E. Documentation inconsistencies (historical files left unchanged)

| # | Inconsistency |
|---|---|
| E1 | `docs/PROGRESS.md` table says phases 05–08 "NOT STARTED", though later sections describe them; Phase 06 tests listed as 22 vs 43 in its status file |
| E2 | Adhkar candidates: roadmap/progress say 31 entries / 9 categories / 13 tests; checker reports 34 / 18; source has 15 tests |
| E3 | `PHASED_ROADMAP.json` describes the earlier 8-phase package plan, not this 13-phase delivery plan. `docs/PHASE_STATUS.md` is now authoritative |

## F. Repository and security

| # | Issue | Status |
|---|---|---|
| S1 | Plaintext GitHub token in `~/.git-credentials` (`credential.helper=store`) | **Fixed** Phase 01: GCM-only auth verified, file removed (with owner approval) |
| S2 | The removed plaintext token was valid (`repo, workflow, gist`), so it should be rotated | Owner action after the Phase 01 PR (see Phase 01 report) |
| S3 | Branch protection / rulesets for private repos are not available on the GitHub Free plan | Accepted. PR-per-phase discipline (D7) instead; no paid upgrade |
| S4 | Shell scripts were committed without the executable bit | **Fixed** Phase 01 |
