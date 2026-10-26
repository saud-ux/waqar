# WAQAR — PHASE 00 REPORT

Status: BLOCKED (inventory complete; GitHub secrets/variables/environment and owner decisions not yet verifiable — see §8)
Git commit: NOT COMMITTED (folder is not a git repository; Phase 00 makes no repo mutations)
Branch: n/a
GitHub repo: https://github.com/saud-ux/waqar. Reachable with the stored git credential, and `git ls-remote` returned **zero refs**, so the repo is empty. Secrets, variables and the `testflight` environment are NOT VERIFIED (no `gh` CLI, no API token available).
CI run: NOT RUN (no workflows exist yet; Xcode work starts in Phase 02/03)
Date: 2026-10-26 · Executor: Claude Code on Windows 11 (MSYS2 bash, Python 3.12.7, Git 2.56.0)

---

## 1. Input package identity

| Item | Finding |
|---|---|
| Working folder | `C:\Users\ASUS\Dropbox\PC\Downloads\وقار` |
| Source ZIP | `Downloads\WAQAR_PHASE_08_WITH_CLAUDE_PROMPT_READY.zip`. All 204 entries are **byte-identical** (SHA-256) to the folder. No missing or extra files. |
| Master prompt | The folder copy `WAQAR_CLAUDE_CODE_GITHUB_TESTFLIGHT_PHASED_MASTER_PROMPT.md` is identical to `Downloads\…_READY.md` (sha256 `f3509d60…17bd8`). |
| File count / size | 204 files, 8.6 MB. Largest are two reference PNGs of about 1.8 MB each. No ZIPs, audio, SQLite, keys or certificates inside. |
| Full manifest | `docs/phases/PHASE_00_FILE_MANIFEST.json`: SHA-256 and size for all 204 files |

### Layout
```
/ (package root)                 00–22 spec/decision docs, START_HERE, manifests, visual sheet
branding/ editable/ references/ ui-references/ ready-for-xcode/   approved visual assets (protected)
config/  notifications/          approved decisions + 10 notification templates (protected)
research/                        source research, legacy starter Swift, preflight tool
progressive/phase-02 … phase-07  SwiftPM packages (state, audio catalog, adhkar, Quran, audio playback, prayer)
progressive/phase-08/WaqarPresentationCore   SwiftPM package (tabs, widget snapshot model)
progressive/phase-08/WaqarXcodeStarter       XcodeGen spec + SwiftUI app + WidgetKit extension sources
docs/PROGRESS.md                 earlier progress log (stale, see §7)
```

## 2. Xcode project / manifest inspection (static, not compiled)

`progressive/phase-08/WaqarXcodeStarter/project.yml`: 2 targets, `Waqar` (application) and `WaqarWidgets` (app-extension), plus 4 packages.

| Check | Result |
|---|---|
| Local package paths `../../phase-02`, `../../phase-07`, `../WaqarPresentationCore` | ✅ all exist; product names match (`WaqarLocalStateCore`, `WaqarPrayerCore`, `WaqarPresentationCore`) |
| Source path `App`, `Widgets` | ✅ exist |
| **Source path `Shared` (listed in BOTH targets)** | ❌ **directory does not exist**. XcodeGen reports missing source paths as a spec error, so generation is expected to fail until this is fixed (Phase 02). The earlier `validate_phase_08.py` never checked this. |
| Remote package `Adhan` `from: 1.5.0` | ✅ tag 1.5.0 exists (latest tag). Its manifest is `swift-tools-version:6.0` (needs Xcode 16+) with iOS 13+. The APIs the adapter calls exist in 1.5.0 (`CalculationMethod.ummAlQura` = Fajr 18.5°, Isha +90 min; `CalculationParameters.adjustments.isha`; `PrayerTimes(coordinates:date:calculationParameters:)` returning an optional). |
| `SWIFT_VERSION: 5.9` | ⚠️ Xcode accepts only `4`, `4.2`, `5`, `6` for this setting, so `5.9` is likely rejected. Needs `5` (verify in Phase 02). |
| Bundle IDs | ❌ placeholders: `bundleIdPrefix: com.example`, `com.example.waqar`, `com.example.waqar.widgets` |
| `DEVELOPMENT_TEAM` | ❌ empty |
| App Group | ❌ placeholder `group.com.example.waqar` in `WaqarPresentationModels.swift:67`. **No `.entitlements` files exist** for either target. |
| Deployment target | iOS 17.0 (app + widget). Packages declare iOS 16 (02–07) and iOS 17 (presentation), which is compatible. |
| Device family | `1` (iPhone only) ✅ |
| Info.plist (app) | Has: DevelopmentRegion `ar`, DisplayName `وقار`, both location usage strings (Arabic), `waqar://` URL scheme, `UILaunchScreen`. **No** CFBundleIdentifier, Executable, Version or ShortVersion keys. XcodeGen's `info:` block regenerates this file and should inject the standard defaults, but it also **overwrites** the file. `CFBundleDevelopmentRegion=ar` exists only in the checked-in plist, not in `project.yml`, so regeneration would drop it. Verify in Phase 02. |
| Info.plist (widget) | DisplayName + `NSExtensionPointIdentifier = com.apple.widgetkit-extension` ✅ |
| Version settings | ❌ no `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` (needed for a monotonic build number, Phases 09–11) |
| Privacy manifest `PrivacyInfo.xcprivacy` | ❌ missing. App and widget both use `UserDefaults` (a required-reason API), so App Store Connect upload will flag it. Needed before Phase 10. |
| `ITSAppUsesNonExemptEncryption` | ❌ not set (Phase 08 export-compliance decision) |
| App icon | ✅ single 1024×1024 universal entry. PNG is 8-bit **RGB with no alpha channel**, which App Store accepts. Same bytes in branding/, ready-for-xcode/ and the starter (sha `46bd28d8…`). |
| Widget extension embed | `embed: true` on dependency ✅; `SKIP_INSTALL: true` ✅ |
| Widget configurations | 10 `StaticConfiguration`s: 4 systemSmall, 2 systemMedium, 1 systemLarge, 3 accessory (rectangular/circular/inline) ✅ matches approval |
| Tabs | 5 tabs in approved order and wording ✅. `waqar://` deep links: quran/adhkar/prayer/qibla, default → home ✅ |
| Duplicate sources | `phase-07/iOS/*.swift` (3 files) are byte-identical copies of `App/Services/*.swift`. One copy should become canonical later. |
| `.xcodeproj`, `Package.resolved`, `.gitignore`, `.github/` | none present |

### Code-level observations (static reading; unverified until Xcode compiles)
1. **Notification permission is not remembered across launches.** `WaqarSession.notificationPermissionGranted` starts `false` on every launch and only becomes true after the user taps "طلب إذن الإشعارات". Rescheduling is skipped after a relaunch.
2. **Adhan default category not applied.** The approved rule "default after consent = adhan category only" (`14_APPROVED_NOTIFICATIONS_AR.md`) is not implemented. Enabled kinds start empty.
3. **No manual-city flow.** The first-launch sheet offers While Using / Always / Not now but has no "اختيار المدينة يدويًا". The approved decision (#6, `location.manual_city: always available`) is therefore Missing.
4. **Khatma undo missing.** The store has `confirmKhatmaPage` but no un-confirm. Decision #5 says the user can undo a confirmation.
5. **No iqama configuration UI.** The planner supports per-prayer offsets, but no settings screen sets them, so iqama never schedules. This is honest but Missing.
6. **Modules 03/04/05/06 are not linked** into the app (audio catalog, adhkar, Quran store, playback). The app shows honest "pending approval" states.
7. App forces `.preferredColorScheme(.light)`, so dark mode is not supported yet.
8. Prayer times come only from GPS plus reverse-geocoded time zone. If geocoding fails, the day list is cleared, which is the intended honest fallback.

## 3. Tests actually run in this environment

Environment: Windows 11 Pro 10.0.26300, MSYS2 (MINGW64) bash, Python 3.12.7 (UCRT). **Swift toolchain: NOT installed. XcodeGen: NOT available. Xcode: impossible on Windows.**

| Command | Environment | Result | Evidence / note |
|---|---|---|---|
| `python -I -B progressive/phase_01_preflight.py` | Win/Py3.12 | ✅ PASS 36/36 | reciters, adhan voices, 10 notification IDs, exact iqama copy, token declarations, icon 1024², no audio |
| `python -I -B progressive/phase_03_preflight.py` | Win/Py3.12 default (cp1252) | ❌ FAIL (crash) | `UnicodeDecodeError`: script uses `read_text()` with no encoding. **Windows portability defect, not a content failure.** |
| `python -I -B -X utf8 progressive/phase_03_preflight.py` | Win/Py3.12 UTF-8 mode | ✅ PASS 32/32 | 26 protected assets hash-identical to the Phase 03 snapshot |
| `python -I -B progressive/phase-04/tools/check_adhkar_data.py` | Win/Py3.12 | ✅ PASS | "34 candidate entries, 18 chapters/categories, 0 released" |
| `python -I -B progressive/phase-05/tools/check_no_quran_db.py` | Win/Py3.12 | ✅ PASS | no Quran DB bundled |
| `python -I -B progressive/phase-05/tools/test_import.py` | Win/Py3.12 | ✅ PASS 13/13 unittest | importer tested on synthetic mini rows only |
| `python -I -B research/tools/waqar_preflight.py` | Win/Py3.12 | ✅ PASS | owner choices, notification copy, assets, zero media |
| `python -I -B progressive/phase-08/tools/validate_phase_08.py` | Win/Py3.12 | ❌ FAIL (crash) | cp1252 decode error, same defect as above |
| same with `-X utf8` | Win/Py3.12 UTF-8 | ❌ FAIL (environment) | PyYAML missing; old Phase-07 ZIP path `/mnt/data/…` absent, so the hash step is skipped; `swiftc` not found, so it crashes at the syntax-parse step. **Not runnable on Windows.** |
| Notification copy verbatim check (Claude script, read-only) | Win/Py3.12 | ✅ 20/20 approved title/body templates present verbatim in `NotificationPlan.swift`; forbidden "حسب/وفق إعداداتك" absent | Fallback variants found for unknown city / no Quran position (see §8 Q-4) |
| Static path/plist/icon/placeholder audit (Claude script, read-only) | Win/Py3.12 | findings in §2 | `Shared` missing; placeholders listed; icon has no alpha |
| Secret / sensitive-file scan | bash grep/find | ✅ clean | no private keys, tokens, `.p8/.p12/.mobileprovision/.env`, audio, sqlite or zip files |
| `swift test` for 7 packages (02–07, Presentation) | — | ⛔ NOT RUN | no Swift on this PC. The **152 XCTest cases** counted in source (14+28+15+6+43+37+9) match the package's own claim of "152 PASS on Linux Swift 6.2.1", but that claim is **unverified here**. They will run on the macOS runner in Phase 03. |
| XcodeGen / `xcodebuild` | — | ⛔ NOT RUN | starts in Phase 02 on GitHub macOS runner |

**Syntax checks ≠ compilation.** No Swift file has been type-checked, linked, or built for iOS by anyone so far.

## 4. Approved assets / decisions

- SHA-256 baseline written: `docs/ASSET_BASELINE_SHA256.json` covers **38 protected files**: branding (4), editable (2), references (6), ui-references (13), ready-for-xcode icon set (2), starter icon set (2), config (2), notifications CSV, `01_PRODUCT_SPEC_AR.md`, `05_DESIGN_TOKENS.json`, `13_OWNER_APPROVED_DECISIONS_AR.md`, `14_APPROVED_NOTIFICATIONS_AR.md`, `WAQAR_VISUAL_REFERENCE_SHEET.jpg`, the approved audio roster. Self-verify run: **ALL 38 MATCH**.
- Cross-check against earlier snapshots: Phase 03 snapshot 26/26 match, Phase 05 25/25, Phase 06 26/26. No historic drift.
- SHA256 comparison: PASS
- Notifications: EXACT MATCH (config JSON = MD = CSV = Swift planner, 10 categories, 20 strings)
- Brand icon: UNCHANGED (C Light, `46bd28d8…`, 1024×1024 RGB)
- No approved file was modified. The only files written are the four new docs listed in §9.

## 5. Feature status matrix

States: **Implemented** (code exists and is wired, not yet Xcode-compiled) · **Starter** (partial or scaffold) · **Missing** · **Needs source clearance** · **Needs real-device test**. Nothing below is production-ready, because nothing has compiled for iOS yet.

| Feature | State | Notes |
|---|---|---|
| Native SwiftUI app shell, RTL, 5 tabs | Starter | source only; never compiled |
| C Light icon in asset catalog | Implemented | bytes verified |
| Approved Home composition | Starter | procedural skyline placeholder; compare to `references/02_*` in Phase 04 |
| Home-first launch + non-blocking location sheet | Implemented (code) · Needs real-device test | sheet lacks manual-city option |
| Manual city selection | **Missing** | approved "always available" |
| While-Using foreground refresh | Implemented (code) · Needs real-device test | `refreshOnAppOpen` on `.active` |
| Always + significant-change updates | Starter · Needs real-device test | escalation logic present; background reschedule unproven |
| Umm al-Qura prayer calc (Adhan 1.5.0) | Starter · Needs validation | not compared to official Saudi tables; Ramadan +30 is gated (never guessed) |
| Time-zone-safe days, last third (Maghrib→next Fajr) | Implemented (pure Swift + tests) | tests not run here |
| 10 notification templates, verbatim | Implemented | 20/20 strings verified |
| Notification scheduling (≤48 pending, owned IDs) | Implemented (code) · Needs real-device test | permission-state bug (§2-1); adhan default (§2-2) |
| Iqama manual time | Starter | planner yes, settings UI missing |
| Iftar only on verified days | Starter | no Ramadan/fasting-day source or UI |
| Prayer "performed" tracker | Implemented (code) | performed-only, matches approval |
| Khatma explicit confirmation | Implemented (code) | undo missing |
| Quran last position / multi-bookmarks (state) | Implemented (state layer) | no reader UI to set them |
| Adhkar daily counters + history (state) | Implemented (state layer) | no adhkar UI (texts gated) |
| Offline Quran text (KFGQPC Hafs) | **Needs source clearance** | importer ready (13 tests); 0 verses bundled; dataset not obtained |
| Hisn al-Muslim adhkar | **Needs source clearance** | 34 candidates / 18 categories, 0 released; scholar + rights review pending |
| Reciter catalog (MP3Quran) | Starter · Needs source clearance | roster exact; API IDs intentionally null; no live snapshot |
| Recitation playback / offline downloads | Starter · Needs source clearance | core + AVPlayer adapter not linked into app; no background URLSession |
| Adhan voices (القطامي، الدوسري) | **Needs source clearance** | no audio bundled; system sound only |
| 10 widgets (4S/2M/1L/3 lock) | Starter · Needs real-device test | compile unproven; data sharing needs App Group |
| App Group app↔widget | **Missing** | no entitlements, placeholder ID |
| Qibla compass / map | Missing | shortcut text only |
| Hijri calendar, Ramadan guide, nearby mosques | Missing | references exist (ui-references 13–15) |
| Dark mode | Missing | forced light |
| Accessibility (Dynamic Type/VoiceOver) | Starter | some labels; fixed small font sizes in Home strip |
| Privacy manifest / export compliance | Missing | needed before upload |
| CI (ios-ci.yml) / TestFlight (testflight.yml) | Missing | Phases 03/09–11 |

## 6. External prerequisites

| Prerequisite | Status | Needed by |
|---|---|---|
| GitHub repo `saud-ux/waqar` | ✅ exists, reachable, **empty** (0 refs) | Phase 01 |
| GitHub auth for API (`gh` CLI) | ❌ `gh` not installed. Git uses a stored credential (`credential.helper=store`) | Phase 01, to verify secrets/vars/env and push |
| Secrets `ASC_KEY_ID`, `ASC_ISSUER_ID` | owner-confirmed · NOT VERIFIED | Phase 08 |
| Variables `APPLE_TEAM_ID`, `APP_BUNDLE_ID=com.saudux.waqar` | owner-confirmed · NOT VERIFIED | Phase 02 (bundle ID), Phase 08 |
| Environment `testflight` (branch `main`) | owner-confirmed · NOT VERIFIED; will show "0 branches" until `main` exists | Phase 09 |
| App ID `com.saudux.waqar` + ASC record `وقار` / `WAQAR-IOS-001` | owner-confirmed | Phase 08/10 |
| Widget bundle ID (proposal `com.saudux.waqar.widgets`) | not registered | Phase 07/08 |
| App Group (proposal `group.com.saudux.waqar`) | not registered | Phase 07 |
| `ASC_PRIVATE_KEY` (.p8 contents) | pending owner | Phase 10 |
| Distribution cert `.p12` + password, 2 provisioning profiles | pending owner | Phase 08/09 |
| GitHub Actions macOS minutes | **cost unknown**. Private-repo macOS minutes bill at a higher rate than Linux and the plan quota is unknown | Phase 02 onward |
| KFGQPC Hafs dataset + permission; adhkar review; audio licences | pending (content gates) | Phase 05 (can stay gated through internal beta) |
| Internal TestFlight group | optional until Phase 10 | Phase 10 |

## 7. Documentation inconsistencies found (not changed)

- `docs/PROGRESS.md` is stale. It says "05–08 NOT STARTED" in its table while later sections describe them, and Phase 06 shows 22 tests where the status file says 43.
- Phase 04 adhkar: `PHASED_ROADMAP.json`/PROGRESS say 31 entries / 9 categories and 13 tests. The checker reports **34 entries / 18 categories** and the source has **15** tests.
- `validate_phase_08.py` depends on `/mnt/data/WAQAR_PROGRESSIVE_BUILD_PHASE_07_2026-10-26.zip` (Linux sandbox path), so its asset-hash step silently skips elsewhere.
- Python tools read files without `encoding='utf-8'`, so 2 of the 7 crash on Windows (fix in Phase 01: tooling only, no content change).

## 8. Risk register

| # | Risk | Likelihood | Impact | Mitigation / phase |
|---|---|---|---|---|
| R1 | First Xcode compile surfaces many SwiftUI/concurrency errors (never compiled) | High | Med | Phase 02/03 iterate on runner; no feature removal |
| R2 | Missing `Shared/` + `SWIFT_VERSION 5.9` break generation/build | Certain/High | Low | Phase 02 manifest fixes |
| R3 | macOS runner minutes cost on private repo | Med | Med | path filters, concurrency, manual dispatch; confirm plan (Q-6) |
| R4 | Upload rejected: missing privacy manifest / export-compliance key | High if unaddressed | Med | add before Phase 10 |
| R5 | Widget shows nothing without App Group | Certain until fixed | Med | register group (Phase 07) |
| R6 | Prayer times differ from official Umm al-Qura tables | Med | High (trust) | Phase 06 comparison across cities/dates |
| R7 | Beta looks empty: Quran/adhkar/audio gated | Certain | Med | honest unavailable states; owner awareness |
| R8 | Notification state bugs (§2-1/2) cause missed reminders | High | High | Phase 06 fix + tests |
| R9 | Secrets exposure during signing work | Low | Critical | names only, no `set -x`, protected env, never in chat |
| R10 | Stored plaintext git credential (`~/.git-credentials`) on this PC | Present | Med | prefer `gh auth login` / Git Credential Manager (Q-1) |
| R11 | Overwrite of checked-in Info.plist by XcodeGen loses `CFBundleDevelopmentRegion=ar` | High | Low | move keys into `project.yml` (Phase 02) |

## 9. Files written in Phase 00 (additive only; nothing existing modified)

- `docs/ASSET_BASELINE_SHA256.json`: 38 protected-asset hashes with a one-line verify command
- `docs/phases/PHASE_00_FILE_MANIFEST.json`: 204-file manifest
- `docs/phases/PHASE_00_REPORT.md`: this report
- `docs/PHASE_STATUS.md`: status dashboard

## 10. Proposed implementation sequence (unchanged from master plan, with Phase-00 inputs)

1. **P01**: Normalize root layout into repo as-is, add `.gitignore`, fix Python UTF-8 reads, first push to empty `main`.
2. **P02**: Fix `project.yml` (Shared, SWIFT_VERSION, real bundle IDs, plist keys, versions), `scripts/ci_generate_project.sh`, first runner generation.
3. **P03**: `ios-ci.yml` on `macos-26` + pinned Xcode 26.x; run 152 package tests + app/widget build.
4. **P04–P07**: UI fidelity and state, content gates, prayer/notification fixes (§2 items), widgets + App Group.
5. **P08–P10**: Signing, privacy manifest, export compliance, archive, first manual TestFlight upload.

## Remaining blockers and owner actions
See the questions asked in chat (GitHub CLI login, widget/App Group IDs, fallback wording, digits, GitHub plan). No secrets are requested.

## Cost / security changes
- None. No network writes, no account changes, no secrets read or printed. Read-only network calls: `git ls-remote` (Adhan tags; the target repo) and raw GitHub file reads of the public Adhan repo.

## Phase exit gate
- **BLOCKED.** The inventory, asset lock, honest feature matrix and risk register are complete, with no destructive changes. Two items remain open: (a) the owner-confirmed GitHub secrets/variables/environment could not be verified without `gh`/API auth; (b) owner answers to the open questions in chat are pending. Once both are resolved this phase can be marked PASS.

## Next recommended owner message
`Proceed to PHASE 01` (after answering the Phase 00 questions)
