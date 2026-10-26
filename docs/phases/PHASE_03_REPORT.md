# WAQAR — PHASE 03 REPORT

Status: PASS
Branch: `phase-03` (from `main@b5f272e`, the PR #2 merge, verified) → PR into `main` (not merged; the owner merges)
Pull Request: https://github.com/saud-ux/waqar/pull/3
CI evidence run (authoritative): https://github.com/saud-ux/waqar/actions/runs/40371711884, commit `6e1b7bb`, success
PR-head re-verification: https://github.com/saud-ux/waqar/actions/runs/40373844836, commit `df94110` (docs added on top of `6e1b7bb`), success. Results identical: 156/156 package tests (7/7 packages), WaqarTests and WaqarUITests passed, TEST and BUILD SUCCEEDED, 0 warnings.
Earlier run (not counted as package-test evidence): https://github.com/saud-ux/waqar/actions/runs/40368407242, commit `ae7520b` (see "False green found and fixed")
Date: 2026-10-26

## Scope
- **Done:** reliable GitHub Actions iOS CI, the existing Swift package tests on macOS, a real iOS Simulator build with executable unit and UI tests, a safe fix for the Swift concurrency warning, and Debug plus unsigned Release validation.
- **Not done:** distribution signing, archive and TestFlight upload. No designs, content gates or notification texts were changed.

## Commits on `phase-03`
| Commit | Summary |
|---|---|
| `ae7520b` | `ios-ci.yml`, `WaqarTests` + `WaqarUITests` targets, the concurrency fix, `WaqarTab.forDeepLink`, validator/generator updates; removes `macos-validate.yml` |
| `6e1b7bb` | The package-test step now fails instead of silently skipping (fix for the false green) |
| (docs commit) | README, KNOWN_ISSUES, RELEASE_GATE_MATRIX, DEVELOPMENT_ON_WINDOWS, PHASE_STATUS, this report |

## What was built

### `.github/workflows/ios-ci.yml` (replaces `macos-validate.yml`)
| Aspect | Setting |
|---|---|
| Triggers | `pull_request` → `main`, `push` → `main`, manual `workflow_dispatch`. `docs/**` and `README.md`-only changes are skipped |
| Permissions | `contents: read`; checkout `persist-credentials: false`; **no secrets or Apple variables used** |
| Pinning | `macos-26`, `/Applications/Xcode_26.6.app`, `ubuntu-24.04`, XcodeGen 2.46.0 (SHA-256), PyYAML 6.0.3, `actions/checkout` v7.0.1 `3d3c42e…`, `actions/upload-artifact` v7.0.2 `cf430e0…` |
| Cost controls | the Linux `static` job gates the macOS job (`needs: static`); superseded runs on a PR or branch are cancelled; timeouts of 10 min (Linux) and 45 min (macOS); diagnostics uploaded **only on failure** (5 days); no caches |
| Job `static` (Linux) | hygiene gate (38 assets on disk and in the index, notifications 20/20, secrets, forbidden files, placeholders, IDs) · phase_01/03 preflights · adhkar · no-Quran-DB · importer tests · research preflight · `validate_phase_08.py` (PyYAML + `swiftc -parse`) |
| Job `ios` (macOS) | `swift test` for 7 packages, each required to report a passing XCTest summary → `ci_generate_project.sh` → pick the newest available iPhone simulator → `xcodebuild test` (Debug, simulator, `CODE_SIGNING_ALLOWED=NO`) → `xcodebuild build` (Release, `generic/platform=iOS`, unsigned) → fail on any compiler warning in `progressive/**.swift` → run summary |

### iOS test targets (in `project.yml`, both in the shared `Waqar` scheme)
- **`WaqarTests`** (unit tests, iOS Simulator, **not hosted**). It links the packages directly, because a hosted bundle would link a second copy of the app's static package code. It also compiles the app's `App/Services/WaqarAdhanSwiftAdapter.swift`, and bundles the protected `config/WAQAR_NOTIFICATION_COPY_AR.json` as a read-only resource. 10 tests:
  - **NotificationCopyOnDeviceTests (3):**
    - All 10 notification kinds are rendered by the real planner and compared **exactly** with the approved templates loaded from the config file at runtime.
    - The iqama copy is exact and contains no "إعداداتك".
    - The plan stays at or under 48 pending notifications, with unique owned IDs.
    - The prayer times used are a labelled synthetic fixture, not a timetable.
  - **PrayerCalculationOnDeviceTests (3):**
    - The Adhan adapter returns 5 ordered prayers on the requested Riyadh local day, with sunrise between Fajr and Dhuhr.
    - Umm al-Qura's Isha comes 90 minutes after Maghrib, and 120 minutes only on a verified Ramadan day (this follows from the method's definition).
    - Invalid coordinates are rejected.
    - **These tests do not compare against official timetables** (Phase 06).
  - **LocalStateOnDeviceTests (4):**
    - The Riyadh midnight boundary is respected.
    - Khatma and prayer state persist when the store is reopened; a page counts once, and the next local day starts empty.
    - The widget snapshot round-trips through UserDefaults, and missing data stays unknown.
    - Deep links route correctly on the device.
- **`WaqarUITests`** (UI tests that launch the real app; they never grant permissions). 4 tests:
  - Home opens first with the 5 approved tabs.
  - The first-launch location sheet shows its choices and can be dismissed with "ليس الآن", with **no system permission prompt**.
  - Each tab shows its screen and its honest content gate: Quran "المصحف برواية حفص", **6/6** adhkar categories "بانتظار الاعتماد", Prayer "غير متاح حتى تحديد الموقع", More "الإشعارات".
  - `waqar://quran`, `waqar://qibla` and `waqar://adhkar` deep links open the right tabs.

### Code changes (behavior preserved)
- **`App/Services/WaqarLocationDriver.swift`:** now `@preconcurrency CLLocationManagerDelegate`. `CLLocationManager` calls its delegate on the thread that created it, and the driver creates it on the main actor. So the main-actor methods are correct, and the attribute adds a runtime main-actor check instead of a silent race. This **removes the only compiler warning**. Swift 5 language mode stays, and no checks were disabled.
- **`WaqarTab.forDeepLink(_:)`** (WaqarPresentationCore) is the existing `onOpenURL` logic moved verbatim into a testable function; `WaqarApp` calls it. 4 new package tests cover it, so the presentation package now has 13 tests.
- **Tooling:** `validate_phase_08.py` and `ci_generate_project.sh` were updated for the 4 targets and the hand-maintained Info.plists. `phase-07/iOS/CANONICAL_SOURCE.md` notes the intentional divergence of the driver.

## Test results (run 40371711884, commit `6e1b7bb`)

**Environment:**
- **Linux:** `ubuntu-24.04`, Swift 6.4, Python 3.12.
- **macOS:** `macos-26-arm64` image 20261013.0424.1, macOS 26.6.2, **Xcode 26.6 (17F113)**, Apple Swift 6.3.3, XcodeGen 2.46.0.
- **Simulator:** **iPhone 17 Pro, iOS 26.5**.

| Check | Result |
|---|---|
| Static job (Linux) | ✅ success: hygiene 12/12, phase_01 36/36, phase_03 32/32, adhkar PASS, no-Quran-DB PASS, importer 13/13, research PASS, `validate_phase_08.py` PASS (13 Swift files parsed) |
| `swift test` phase-02 WaqarLocalStateCore | ✅ 14 / 0 failures |
| `swift test` phase-03 WaqarAudioCatalogCore | ✅ 28 / 0 |
| `swift test` phase-04 WaqarAdhkarCore | ✅ 15 / 0 |
| `swift test` phase-05 WaqarQuranCore (system SQLite) | ✅ 6 / 0 |
| `swift test` phase-06 WaqarAudioPlaybackCore | ✅ 43 / 0 |
| `swift test` phase-07 WaqarPrayerCore | ✅ 37 / 0 |
| `swift test` phase-08 WaqarPresentationCore | ✅ 13 / 0 |
| **Swift package total** | ✅ **156 / 156, 7 of 7 packages** |
| `WaqarTests` (iOS Simulator) | ✅ 10 / 10 |
| `WaqarUITests` (iOS Simulator, real app launch) | ✅ 4 / 4 |
| Debug simulator build + tests | ✅ `** TEST SUCCEEDED **` |
| Unsigned Release build (generic iOS device, arm64) | ✅ `** BUILD SUCCEEDED **`; `WaqarWidgets.appex` embedded in `Release-iphoneos/Waqar.app/PlugIns` and passes `ValidateEmbeddedBinary` |
| Compiler warnings in WAQAR sources (Debug + Release) | ✅ **0** |
| Job duration | static 46 s; macOS 11 min 24 s |

Windows checks before the push: hygiene 12/12, `bash -n` on all scripts, workflow has no tabs, the validator parses, and the counting logic was tested locally against tab-prefixed, missing and failing logs.

## False green found and fixed (transparency)
- **What happened:** run 40368407242 reported success, but its package-test step had executed **only `progressive/phase-02`**. XCTest's summary line starts with a tab, my count parsing produced text, and the resulting bash arithmetic error aborted the package loop while the step still exited 0. Only phase-02's 14 tests ran.
- **Fix (`6e1b7bb`):** tabs are stripped, a numeric 0-failure summary is required from each package, and all 7 must report or the step fails.
- **Result:** only the corrected run counts as package-test evidence. That run's simulator tests and builds also passed independently.

## Approved assets / decisions
- **Assets:** SHA-256 comparison **PASS**, 38/38 on disk and in the git index (CI static job and local).
- **Notifications:** **EXACT MATCH**. All 10 templates are verbatim in the planner (static check), and the rendered output equals the protected config at runtime on iOS (`testEveryKindMatchesApprovedTemplateExactly`).
- **Brand icon:** **UNCHANGED**.
- **App content:** the 5 tabs, 10 widgets, gated Quran/adhkar/audio and light-only UI are unchanged. The UI tests assert the gates are still in place.

## Remaining issues
| Severity | Issue | Target |
|---|---|---|
| High (release) | Widget App ID + App Group not registered with Apple; App Group sharing unverified on device | P07/P08 (owner) |
| High (release) | `PrivacyInfo.xcprivacy` missing (UserDefaults required-reason API) | before P10 |
| Medium | Feature gaps F1–F14 (notification permission persistence, manual city D10, khatma undo, iqama UI, Arabic-Indic digits D6, …) | P04–P06 |
| Medium | Prayer times not yet compared with official Saudi tables | P06 |
| Low | Orientation default awaiting an owner decision (X15) | P04 |
| Low | No relaunch-persistence UI test, RTL layout snapshots or accessibility audit yet | P04 |
| Low | `ITSAppUsesNonExemptEncryption` undecided | P08 |
| Info | A `push` to `main` after merging re-runs the full macOS job (about 11–12 min). Kept because the master plan requires CI on `main`; can be limited later if minutes run short | — |
| Info | For `pull_request` events GitHub evaluates `paths-ignore` against the **whole PR diff**, so a docs-only commit pushed to a PR that also changes code still runs CI (seen with `df94110`). Report-only follow-up commits use `[skip ci]`. This commit does; its code was verified by run 40373844836 | ongoing |

## Cost / security
- **macOS usage this phase:** 3 macOS jobs (≈14 + ≈11.5 + ≈11 min). Queue waits (about 5 min for run 1) aren't billed. Free-plan macOS minutes count at a higher multiplier.
- **No paid services**, plan changes or caches.
- **Secrets:** none read or used. CI uses no Apple variables at all.
- **Sign-in:** GitHub sign-in was renewed through Git Credential Manager after the owner's token rotation. There is still no plaintext credential file, and `credential.helper` is `manager` only.

## Phase exit gate
**PASS.** A real GitHub Actions run (40371711884) shows:
- successful XcodeGen generation
- a successful app + widget build in Debug (simulator) and Release (unsigned device)
- 156/156 package tests and 14/14 iOS Simulator tests passing
- 0 WAQAR compiler warnings

## Next recommended owner message
`Proceed to PHASE 04` (after merging PR #3)
