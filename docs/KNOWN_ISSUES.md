# WAQAR — Known issues and gaps

Consolidated from the Phase 00 forensic inventory (`docs/phases/PHASE_00_REPORT.md`) and Phase 01. Each item names the phase that fixes it. Status: **Open**, **Fixed** (with commit), or **Gated** (waiting on content or rights).

## A. XcodeGen / Xcode project (`progressive/phase-08/WaqarXcodeStarter/project.yml`)

| # | Issue | Evidence | Fix in | Status |
|---|---|---|---|---|
| X1 | Both targets listed source path `Shared`, which does not exist | `ls Shared` → not found | P02 | **Fixed** (P02): removed; shared code is the `WaqarPresentationCore` package, already linked by both targets |
| X2 | `SWIFT_VERSION: 5.9` is not a value Xcode accepts | static reading | P02 | **Fixed** (P02): `'5.0'` (Swift 5 language mode) under Swift 6.3.3 / Xcode 26.6 |
| X3 | Placeholder bundle IDs `com.example.*` | hygiene script | P02 | **Fixed** (P02): `com.saudux.waqar`, `com.saudux.waqar.widgets`; the hygiene gate now fails on any `com.example` |
| X4 | `DEVELOPMENT_TEAM: ''` | — | P02 | **Fixed** (P02): `${WAQAR_DEVELOPMENT_TEAM}`, filled from `vars.APPLE_TEAM_ID` by `scripts/ci_generate_project.sh` (verified "set" on the runner) |
| X5 | App Group placeholder; no entitlements files | — | P02/P07/P08 | **Fixed in config** (P02) and **used by the P07 widget data**: both entitlements + `WaqarWidgetStorage.appGroup` = `group.com.saudux.waqar`. **Owner reported done (2026-10-27, not independently verified):** the group and the widget App ID are registered and App Groups is enabled on both App IDs. **Still open:** sign both targets (P09). Unsigned Simulator builds may not share the container, so widgets can show their empty state there |
| X6 | XcodeGen `info:` would overwrite `App/Info.plist` and drop `CFBundleDevelopmentRegion=ar` | static reading | P02 | **Fixed** (P02): complete hand-maintained plists via `INFOPLIST_FILE`; the generator verifies they are unchanged after generation |
| X7 | No `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` | — | P02 / P09 | **Fixed** (P02): `1.0.0` / `1` at project level (app and widget match). Per-upload monotonic build number remains P09 |
| X8 | No `PrivacyInfo.xcprivacy` for app or widget, though both use `UserDefaults` (a required-reason API) | file search | before P10 | **Fixed in config** (P08; **macOS CI pending**): app manifest UserDefaults `CA92.1` + `1C8F.1`, FileTimestamp `C617.1`; widget UserDefaults `1C8F.1`; no tracking, no collected data. Copied as resources by `project.yml`; CI will check both are inside the Release bundles. `scripts/check_release_config.py` re-scans the sources |
| X9 | `ITSAppUsesNonExemptEncryption` not declared | Info.plist keys | P08 (decide from actual crypto use) | **Fixed in config** (P09, owner approved 2026-10-27): `ITSAppUsesNonExemptEncryption = NO` in `App/Info.plist`; `check_release_config.py` requires it and the signed-`.ipa` check verifies it |
| X10 | Project never generated or compiled | — | P02/P03 | **Fixed** (P02): generated with XcodeGen 2.46.0 and an unsigned Debug iOS Simulator build **succeeded** on `macos-26` / Xcode 26.6 ([run 40365283229](https://github.com/saud-ux/waqar/actions/runs/40365283229)). Release config, tests and simulator launch remain P03+ |
| X11 | Three iOS adapters duplicated in `phase-07/iOS/` and `App/Services/` | `cmp` | P02 | **Resolved** (P02): `App/Services/` is canonical and compiled; `phase-07/iOS/` is a non-compiled snapshot (`CANONICAL_SOURCE.md`). Nothing compiles twice |
| X12 | `Adhan` requires swift-tools 6.0 (Xcode 16+) | tag + manifest | P02 | **Fixed** (P02): pinned `exactVersion: 1.5.0`; resolved and compiled on Xcode 26.6 |
| X13 | Widget extension had no valid WidgetKit entry point (`WaqarWidget` lacked `init()`), the first macOS compiler error | [run 40364748745](https://github.com/saud-ux/waqar/actions/runs/40364748745) | P02 | **Fixed** (P02): one `Widget` type per approved configuration, same kinds/families/views |
| X14 | Swift 6 concurrency warning: `WaqarLocationDriver`'s conformance to `CLLocationManagerDelegate` crosses into main actor-isolated code (an error in Swift 6 mode) | run 40365283229 | P03 | **Fixed** (P03): `@preconcurrency CLLocationManagerDelegate`. The manager is created on the main actor, so callbacks arrive on the main thread, now checked at runtime. CI fails on any compiler warning in WAQAR sources |
| X15 | Supported orientations set to the Xcode iPhone default (portrait + landscape) because no approved decision exists; approved designs and Phase 04 screenshots are portrait | Info.plist | Owner decision (unchanged in P04 and P05, as instructed) | **Fixed in config** (P09, owner decision D13, 2026-10-31): portrait only plus `UIRequiresFullScreen`, which also clears the Xcode orientation warning; checked by `check_release_config.py` |
| X16 | Only the Debug simulator configuration was validated | workflow | P03/P09 | **Fixed for unsigned builds** (P03): CI builds Release for a generic iOS device with signing disabled. Signed Release/archive remains P09 |
| X17 | The first Phase 03 CI run reported a false green for Swift package tests (a tab-prefixed XCTest summary broke the count parse and only phase-02 ran) | [run 40368407242](https://github.com/saud-ux/waqar/actions/runs/40368407242) | P03 | **Fixed** (P03): the step fails without a numeric 0-failure summary from every one of the 7 packages |
| X18 | WaqarQuranCore's pkg-config SQLite resolved to Homebrew's macOS dylib, so the iOS test bundle failed to link ([run 40393311698](https://github.com/saud-ux/waqar/actions/runs/40393311698)) | P05 | **Fixed** (P05): Apple platforms use the SDK `SQLite3` module; `CSQLite` is Linux-only |
| X19 | No signing assets yet: no usable Apple Distribution `.p12` or App Store profiles provided | `check_release_config.py --github` (names only) | P08 owner → P09 | **Owner steps done, VERIFIED (metadata) 2026-10-27** (Phase 08 report, section N): existing certificate reused (key matched), `.p12` built, both App Store profiles `RESULT: OK` with it, all 7 secret names present. **Still open:** the Phase 09 signed archive (PASS) and the scripted names check |
| X20 | `dependsOnHighLatitudeRule` flagged Saudi summer days as high-latitude approximations (the seventh-of-the-night limit binds at ~90 min before sunrise although the active rule does not): 2 tests would fail, false notice in the UI | Pre-CI audit C1 (Python port of Adhan 1.5.0 vs the 976 KACST rows) | P06 | **Fixed** (`e990eda`): only the active rule counts, plus "no twilight time". **macOS CI pending** |
| X21 | `scripts/ci_generate_project.sh` plist loop had a literal `\n`, so `plutil -lint …/n` stopped project generation | Pre-CI audit C2 (reproduced with bash) | P08 | **Fixed** (`13f70c0`). **macOS CI pending** |
| X22 | `push: main` re-ran the full suite after every merge of an already-tested PR (macOS minutes count 10×) | Billing review | P06 | **Changed** (`e990eda`, owner decision): CI runs on pull requests into `main` and by hand only |

## B. App behavior gaps (code reading; to be confirmed by tests)

| # | Issue | Fix in | Status |
|---|---|---|---|
| F1 | `notificationPermissionGranted` reset to `false` each launch, so notifications were not rescheduled after relaunch | P06 | **Fixed** (implemented in P06; **macOS CI pending (Actions quota exhausted)**): the real `UNUserNotificationCenter` status is read at launch and on every activation |
| F2 | Approved default "after consent, adhan category only" was not applied | P06 | **Fixed** (implemented in P06; **macOS CI pending (Actions quota exhausted)**): the first grant enables adhan only; saved choices are kept |
| F3 | No manual city selection | P06 | **Fixed** (implemented in P06; **macOS CI pending (Actions quota exhausted)**): offline city picker (GeoNames, 1683 places, KSA + GCC + international) and a manual-city choice on first launch |
| F4 | Khatma confirmation could not be undone | P04 | **Fixed** (P04): `undoKhatmaPage` + Quran-tab undo with confirmation dialog; UI test confirms, relaunches, then undoes |
| F5 | No iqama settings UI | P06 | **Fixed** (implemented in P06; **macOS CI pending (Actions quota exhausted)**): per-prayer user-entered iqama (offset or fixed time), off until configured |
| F6 | Western digits instead of Arabic-Indic (D6) | P04/P06 | **Fixed** (P04 UI and widgets; P06 notification dynamic values, implemented in P06; **macOS CI pending (Actions quota exhausted)**) |
| F7 | Unknown-city fallback texts (D5) not yet in tests | P06 | **Fixed** (implemented in P06; **macOS CI pending (Actions quota exhausted)**): planner tests for named and unknown city, adhan and iftar |
| F8 | Packages 03/04/05/06 (audio catalog, adhkar, Qur'an store, playback) are not linked into the app | P05 | **Fixed** (P05): all four linked into the app and tests; the Phase 06 iOS player sketch is superseded by `App/Services/WaqarRecitationPlayer.swift` |
| F9 | Dark mode forced off (`.preferredColorScheme(.light)`). Accepted for the first beta (D8) | D31 | **Fixed** (D31, 2026-11-03): «فحمي دافئ» with a تلقائي/فاتح/داكن setting. Widgets are still light-only |
| F10 | Qibla compass/map, Hijri calendar, Ramadan guide, nearby mosques are not implemented | P04–P07 / later | **Partly fixed:** Qibla «المحراب» (D18), Hijri calendar (D24, D25, D29) and Ramadan (D30) are built. Nearby mosques: in-app MapLibre map + list from OpenStreetMap via Overpass API (D139–D141, no Apple Maps); pending CI and device verification. |
| F11 | Home composition vs `references/02_HOME_LAYOUT_*` | P04 | **Improved** (P04): approved order, overlapping next-prayer card, 6-entry strip with sunrise, ring, settings button, approved palette. Remaining deliberate differences: rounded inset header instead of a full-bleed photo; no photographic Quran/landscape art (no licensed assets, so none were invented) |
| F12 | Fixed small font sizes and heights broke Dynamic Type | P04 | **Fixed** (P04): text styles only; strip, shortcuts and progress cards reflow at accessibility sizes; header grows; verified with an AccessibilityXXXL UI test + screenshots |
| F13 | Umm al-Qura results not compared with official Saudi timetables | P06 | **Compared** with 976 official KACST days; the official tables round entries up and sunrise down, adopted; Python port 5851/5856 within ±1 min. The iOS comparison test is pending macOS CI |
| F14 | No reader UI sets the last position or adds bookmarks | P05 | **Fixed** (P05): the reader saves a verse anchor on open and on page change, offers long-press save/bookmark plus a toolbar bookmark; resume and bookmarks reopen the exact verse. UI test across relaunch |
| F15 | Home bug: the Qibla shortcut opened More instead of the Prayer section | P04 | **Fixed** (P04) |
| F16 | Adhkar daily counters + history exist in the store (tested) but no counter UI is shown | P05 | **Built, source-gated**: 94 bundled entries now have owner approval recorded (D16, 2026-11-02), and the app enforces `mayPublish`. Morning/evening counters work for released entries. Independent scholarly proofreading and written third-party licensing evidence remain unverified; do not claim either occurred. |
| F17 | Hijri date (Home, Prayer, More) uses iOS's Umm al-Qura calendar with no user day offset | Hijri calendar (D24, D29) | **Fixed** (D29, 2026-11-03): a user correction of one day before or after applies to every Hijri date in the app |
| F19 | Khatma ring percentage rounds to whole percent, so 1 of 604 pages shows "٠٪" while the count reads "١ من ٦٠٤" (seen in a P04 screenshot) | P05 | **Fixed** (P05): `progressPercent`: "أقل من ١٪" below 1%, floor otherwise, never 100% before completion |
| F20 | Scrolled tab content showed under the status bar | P06 | **Fixed** (implemented in P06; **macOS CI pending (Actions quota exhausted)**): ivory top safe-area inset in `WaqarPage` |
| F21 | An ayah's end mark (U+06DD + number) could wrap onto its own line | P06 | **Fixed** (implemented in P06; **macOS CI pending (Actions quota exhausted)**): display-only U+2060 word joiner; every official scalar kept (test over 6236 verses) |
| F22 | Search field: typed Arabic sat on the left with an English keyboard | P06 | **Fixed** (implemented in P06; **macOS CI pending (Actions quota exhausted)**): UIKit field, right-aligned and forced RTL |
| F23 | Widget rendering on the Home Screen / Lock Screen cannot be driven by XCUITest | P07 | Open: logic is unit-tested; appearance needs Xcode previews or a device check (Phase 07 report, section H) |
| F24 | Phase 07 is stacked on unmerged Phase 06 (`phase-07` from `phase-06`@70d81a2), and Phase 08 on Phase 07 (`phase-08` from `phase-07`@b945442) | P07/P08 | **Resolved** (D12, 2026-10-29): the three phases merged together in PR #6 (`3b354c4`); no history rewrite |
| F25 | Qibla dial drawn as a mirror image under the app's RTL layout: clockwise جنوب→شرق→شمال→غرب, Kaaba mark on the wrong side, so the turn direction was reversed (owner screenshots of build 4.1, 2026-11-02) | Qibla | **Fixed in code** (2026-11-02): the dial was forced left-to-right, then replaced by the «المحراب» screen (D18), which is also laid out left-to-right. **Device check pending** |
| F18 | Prayer and Quran confirm-button styles: prominent buttons inside ink-styled cards need an explicit label colour (caught by a P04 screenshot) | P04 | **Fixed** (P04) |

## C. Content and rights gates (honest gated beta, D9)

| # | Gate | Status |
|---|---|---|
| G1 | Official KFGQPC Hafs dataset (114 surahs / 6,236 ayahs / 604 pages / 30 juz), checksum and permission | **Cleared for internal beta by owner approval** (P05): v15.0 bundled, provider checksum matched, validator 18/18. Not a written KFGQPC grant; no verse-by-verse proofreading. See `docs/content/CONTENT_SOURCES_REPORT.md` |
| G2 | Hisn al-Muslim adhkar: **94 owner-approved entries / 19 source categories**, released through `mayPublish` with verified Quran passages gated by the official corpus. The supplied rights URL references the source API, **not a written licence**, and the recorded reviewer is the app owner, **not a verified independent scholar**. | **Owner-approved in code (D16); external scholarly review and written distribution rights not independently verified.** Do not invent a sign-off. See `docs/content/ADHKAR_REVIEW_REPORT.md`. |
| G3 | Reciter audio (MP3Quran): per-operation rights (stream/download/bundle). P05: metadata for the 5 approved reciters bundled (عمر بن ضياء absent from the catalog) | **Cleared for 4 reciters (D28, 2026-11-03):** streaming + in-app download, based on MP3Quran's published grant to developers; 433 verified tracks. عمر بن ضياء still unavailable. Bundling is not used |
| G4 | Adhan recordings (القطامي، الدوسري): no audio bundled; system sound only | Gated |
| G5 | City dataset licence and attribution (D10) | **Cleared** (P06): GeoNames CC BY 4.0, attribution shown in the app; Wikidata CC0; checksum pinned. Arabic-name review recommended (290 English-only, 28 of them Saudi) |

## D. Windows environment limitations

| # | Limitation | Consequence | Mitigation |
|---|---|---|---|
| W1 | No Swift toolchain on the owner PC | XCTest suites cannot run locally; they are **not** claimed as passing | Run on GitHub macOS runner. **P06: the runner is unavailable (Actions quota exhausted), so all P06 Swift code is uncompiled** |
| W2 | No Xcode/XcodeGen on Windows (impossible) | No app/widget build, simulator or archive locally | macOS runner. Since P02: `.github/workflows/macos-validate.yml` |
| W8 | A `workflow_dispatch` workflow can only be started by hand once its file is on `main` | Phase-branch pushes don't trigger CI; opening or updating the PR does | **Resolved** (P03): `ios-ci.yml` runs on pull requests and on `main`; `macos-validate.yml` removed |
| W3 | Python's default encoding is cp1252 | Two package tools crashed on Arabic text | **Fixed** in Phase 01 (explicit UTF-8) |
| W4 | `validate_phase_08.py` needs PyYAML, `swiftc`, and a `/mnt/data/...` ZIP from the original Linux sandbox | Cannot pass on Windows | **Resolved** (P03): runs in the Linux `static` CI job (PyYAML 6.0.3 in a venv, Swift on ubuntu-24.04). The old-ZIP hash step is skipped there; the hygiene gate covers it |
| W5 | Git `core.autocrlf=true` rewrote CRLF CSVs to LF in the initial commit, so the approved notification CSV no longer matched its baseline | **Fixed** in Phase 01 (`.gitattributes` `*.csv -text`; bytes restored) |
| W6 | The repository lives inside a Dropbox folder; syncing `.git` while git runs can corrupt it | Avoid editing from two machines at once; consider moving the clone outside Dropbox later | Owner choice |
| W7 | Python in this MSYS2 install has no CA bundle for `urllib` HTTPS; the Windows Python also hit intermittent certificate errors on 2026-10-27 | `fetch_live_catalog.py` and `check_release_config.py --github` may fail on TLS locally | Use the Windows Python and re-run; the checker reports "could not read" instead of a false result |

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

## G. Adhan notification sound (2026-11-15)

| # | Point | Status |
|---|---|---|
| A1 | Rights of the supplied adhan recording | **Resolved** (D59): the owner stated it is his own voice; the clip is pinned in `config/WAQAR_CONTENT_SOURCES.json` |
| A2 | iOS plays at most 30 seconds as a notification sound | Accepted: the first 24.3 seconds are bundled; the full adhan cannot play from a notification |
| A3 | The cut point was chosen from the pauses in the waveform, not by ear; the sound was never played on a device | Owner listens to the clip; test on an iPhone with the ringer on |
| A4 | The second adhan clip (D60) is stated by the owner to be his brother's voice | **Resolved on the owner's statement** (2026-11-15): «اخوي موافق», and the clip approved. No written consent from the brother is kept in the repository |
| A5 | A third recording was supplied as «صوت اخي الكبير». Its file name reads `July_6_2012__Sheikh_Ali_Mullah_in_Malaysia_-_Isha_Adhaan.mp3` (3:52; SHA-256 `d22c642f…f4ed2`), which names a public muezzin and a recorded event, and it carries the tags of a converted online video. **Not bundled**: the rights gate needs the performer's or the publisher's permission on record | Owner then said he renamed the file by mistake. Still not bundled: the name matches a published video title and the file carries online-video tags. Owner provides the permission, or a recording made for the app |
| A6 | The first two recordings (D59, D60) were converted with the same tool; the second carries the same online-video tags. They are recorded as the owner's and his brother's voices on the owner's statement only | **Resolved on the owner's statement** (2026-11-15) for both clips |
