# WAQAR — PHASE 02 REPORT

Status: PASS
Branch: `phase-02` (from `main@a5e9ab3`, the PR #1 merge) → PR into `main` (not merged; the owner merges)
GitHub repo: https://github.com/saud-ux/waqar (private)
Pull Request: https://github.com/saud-ux/waqar/pull/2 (open, not merged)
macOS validation (final): https://github.com/saud-ux/waqar/actions/runs/40365283229, success
macOS validation (first, exposed 1 compiler error): https://github.com/saud-ux/waqar/actions/runs/40364748745, failure
Date: 2026-10-26

## Scope
This phase made the XcodeGen starter a correct, reproducible native iOS project and proved generation plus compilation on a GitHub-hosted Mac. It contains no UI redesign, no feature work, no signing and no upload.

## Commits on `phase-02`

| Commit | Summary |
|---|---|
| `1d37aac` | Cherry-pick of the last Phase 01 report fix (`3d0ccab`). It was pushed after PR #1's merge point, so it was missing from `main` |
| `34cdec3` | `project.yml` repair, complete Info.plists, entitlements, App Group constant, canonical-adapter note, stricter hygiene gate |
| `09f8c6b` | `scripts/ci_generate_project.sh`, `generate_project.sh` delegation, `.github/workflows/macos-validate.yml` |
| `8ccc68b` | Valid WidgetKit entry point (fix for the one compiler error found by run 1) |
| (docs commit) | README, KNOWN_ISSUES, RELEASE_GATE_MATRIX, DEVELOPMENT_ON_WINDOWS, PHASE_STATUS, this report |

## C. Project fixes

### XcodeGen (`progressive/phase-08/WaqarXcodeStarter/project.yml`)
| Setting | Before | After | Why |
|---|---|---|---|
| Sources | `App` + `Shared` (app); `Widgets` + `Shared` (widget) | `App` (app); `Widgets` (widget) | `Shared/` never existed. All app↔widget shared code (`WaqarWidgetSnapshot`, `WaqarWidgetStorage`, `WaqarTab`) is already in the `WaqarPresentationCore` package linked by both targets, so no empty folder is needed and nothing compiles twice |
| `SWIFT_VERSION` | `5.9` (invalid build-setting value) | `'5.0'` | Swift 5 language mode on the Swift 6.3.3 compiler; Swift 6 mode was not enabled. Compiler checks are untouched |
| `bundleIdPrefix` | `com.example` | `com.saudux` | |
| App `PRODUCT_BUNDLE_IDENTIFIER` | `com.example.waqar` | `com.saudux.waqar` | matches `vars.APP_BUNDLE_ID` |
| Widget `PRODUCT_BUNDLE_IDENTIFIER` | `com.example.waqar.widgets` | `com.saudux.waqar.widgets` | D1 |
| `DEVELOPMENT_TEAM` | `''` | `${WAQAR_DEVELOPMENT_TEAM}` | The generator fills it from `APPLE_TEAM_ID`. XcodeGen leaves an unset `${VAR}` literal (verified in XcodeGen 2.46.0 source), so the script always exports it, empty if needed |
| `CODE_SIGN_STYLE` | (unset) | `Automatic` | placeholder until the Phase 08/09 signing decision; unsigned builds pass `CODE_SIGNING_ALLOWED=NO` |
| Versions | none | `MARKETING_VERSION 1.0.0`, `CURRENT_PROJECT_VERSION 1` (project level) | app and widget versions must match. Build-number method: the release workflow (Phase 09) overrides `CURRENT_PROJECT_VERSION` per upload attempt (proposed: `github.run_number` + attempt offset, or the latest App Store Connect build + 1) |
| `developmentLanguage` | (default `en`) | `ar` | Arabic project development region |
| Info.plist handling | `info:` block (XcodeGen rewrote the file and would drop `CFBundleDevelopmentRegion=ar`) | `INFOPLIST_FILE` + `GENERATE_INFOPLIST_FILE: 'NO'` | generation no longer touches approved metadata; the script verifies this on every run |
| Entitlements | none | `CODE_SIGN_ENTITLEMENTS` per target | App Group |
| Adhan | `from: 1.5.0` | `exactVersion: 1.5.0` | reproducible; resolved to revision `a6fa2deee80c5abb0b9ad04466f8ab12b53144e7` on the runner |
| Schemes | none defined | `scheme: {}` on both targets | shared `Waqar` and `WaqarWidgets` schemes for `xcodebuild -scheme` |
| YAML booleans | bare `false`/`true` risk | `'YES'`/`'NO'` quoted | avoids YAML boolean coercion |

### Info.plist (both hand-maintained; every original key/value preserved byte-for-byte, checked by script)
- **App:**
  - Unchanged: `CFBundleDevelopmentRegion ar`, `CFBundleDisplayName وقار`, both approved Arabic location usage strings, `waqar://` URL scheme, `UILaunchScreen`.
  - Added: standard bundle keys via build settings (`$(PRODUCT_BUNDLE_IDENTIFIER)`, `$(MARKETING_VERSION)`, `$(CURRENT_PROJECT_VERSION)` …), `CFBundleLocalizations [ar]`, `LSRequiresIPhoneOS`, and `UISupportedInterfaceOrientations` (Xcode iPhone default; owner decision pending, KNOWN_ISSUES X15).
  - **Background modes:** none added. Audio is rights-gated, and significant-change location does not need a background mode, so no unapproved capability is declared.
- **Widget:** `CFBundleDisplayName ودجات وقار` and `NSExtensionPointIdentifier com.apple.widgetkit-extension` preserved. Standard bundle keys and `CFBundleDevelopmentRegion ar` added.

### App Group and entitlements
- `App/Waqar.entitlements` and `Widgets/WaqarWidgets.entitlements` both contain `com.apple.security.application-groups = [group.com.saudux.waqar]`.
- `WaqarWidgetStorage.appGroup` (the shared persistence identifier used by the app writer and the widget reader) is now `group.com.saudux.waqar`.
- **Not claimed:** working App Group data sharing. It needs Apple registration of the group and the widget App ID, signed provisioning and a device test (Phase 07/08).

### Widget extension
- **Fix:** run 1 failed with `WaqarWidgets.swift:186:8: error: type 'WaqarWidget' does not conform to protocol 'Widget'`, because WidgetKit requires `init()`.
  - Each of the 10 approved configurations is now its own `Widget` type built by a shared `waqarWidgetConfiguration(_:)`.
  - The kinds (`waqar.widget.*`), families (4 small, 2 medium, 1 large, 3 Lock Screen), Arabic titles, views and deep links are unchanged. No mock UI.
- **Verified in run 2:** `WaqarWidgets.appex` is copied into `Waqar.app/PlugIns/` and passes `ValidateEmbeddedBinary`. `SKIP_INSTALL YES`.

### Duplicate adapters
- `App/Services/` is the canonical, compiled location.
- `phase-07/iOS/` is a byte-identical, non-compiled Phase 07 snapshot, documented in `progressive/phase-07/iOS/CANONICAL_SOURCE.md`. No target or package referenced it, so nothing ever compiled twice. Nothing was deleted.

### Swift packages
| Package | Source | Tools | Result on runner |
|---|---|---|---|
| WaqarLocalStateCore (`WaqarLocalState`) | `../../phase-02` | 5.9 | manifest read, compiled |
| WaqarPrayerCore | `../../phase-07` | 5.9 | manifest read, compiled |
| WaqarPresentationCore | `../WaqarPresentationCore` | 5.9 | manifest read, compiled |
| Adhan (batoulapps, MIT) | GitHub, `exactVersion 1.5.0` | 6.0 | resolved `a6fa2de…`, compiled |

No folders were moved or renamed, and no library was replaced. Packages 03–06 are still not linked to the app (unchanged; KNOWN_ISSUES F8).

## D. Validation

### Windows (owner PC; Python 3.12, Git Bash)
| Check | Result |
|---|---|
| `scripts/check_repo_hygiene.py` | ✅ 12/12: 38 assets on disk + index, notifications 20/20 verbatim, no forbidden files, size, secret scan, **no placeholder IDs**, **app/widget/App Group IDs match** |
| `progressive/phase_01_preflight.py` | ✅ 36/36 |
| `progressive/phase_03_preflight.py` | ✅ 32/32 |
| adhkar data / no Quran DB / importer (13 tests) / research preflight | ✅ PASS / PASS / 13 OK / PASS |
| `bash -n` on all shell scripts | ✅ 10/10, all mode 100755, LF |
| Python `ast.parse` on all tracked `.py` | ✅ 10/10 |
| Plist round-trip (all original keys preserved) | ✅ app 16 keys, widget 10 keys |
| Widget registration (10 types ↔ 10 enum cases) | ✅ static check |
| `validate_phase_08.py` | ⛔ not runnable on Windows (PyYAML, swiftc), unchanged limitation W4 |
| Swift package unit tests (152) | ⛔ **not run** (no Swift on Windows; not part of this workflow). Phase 03 |

### macOS (GitHub-hosted runner)
| Item | Run 1 (`09f8c6b`) | Run 2 (`8ccc68b`) |
|---|---|---|
| URL | [40364748745](https://github.com/saud-ux/waqar/actions/runs/40364748745) | [40365283229](https://github.com/saud-ux/waqar/actions/runs/40365283229) |
| Image | `macos-26-arm64`, image 20261013.0424.1, macOS 26.6.2 (25G83) | same |
| Xcode / Swift | Xcode 26.6 (17F113), Apple Swift 6.3.3 | same |
| XcodeGen | 2.46.0, zip SHA-256 verified | same |
| Required paths, plist lint, package manifests | ✅ | ✅ |
| Generation | ✅ `Created project at …/Waqar.xcodeproj` | ✅ |
| Info.plist / entitlements unchanged by generation | ✅ | ✅ |
| Targets | `Waqar`, `WaqarWidgets` ✅ | ✅ |
| Schemes | `Waqar`, `WaqarWidgets` (+ package schemes) ✅ | ✅ |
| Bundle IDs in project, no `com.example` | ✅ | ✅ |
| Development team | set from `APPLE_TEAM_ID` (value not printed) | same |
| `xcodebuild -resolvePackageDependencies` | ✅ Adhan 1.5.0 | ✅ |
| Command | `xcodebuild build -scheme Waqar -configuration Debug -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO` | same |
| Result | ❌ `** BUILD FAILED **`, 1 error (widget `init()`) | ✅ **`** BUILD SUCCEEDED **`**, 0 errors, 1 Swift warning |
| Duration | ≈1.5 min | ≈2 min |

The remaining warning: `WaqarLocationDriver.swift:9:51: conformance of 'WaqarLocationDriver' to protocol 'CLLocationManagerDelegate' crosses into main actor-isolated code and can cause data races; this is an error in the Swift 6 language mode` (KNOWN_ISSUES X14, Phase 03/06).

**What this does NOT prove:**
- The app was not launched in a simulator, and no unit, UI or snapshot tests ran.
- The Release configuration was not built, nothing was signed or archived, and no device run happened.
- No feature is shown to work at runtime. Building successfully does not mean the features are complete.

## E. Xcode build summary
- Runner: GitHub-hosted `macos-26` (arm64), image 20261013.0424.1.
- Toolchain: Xcode 26.6 (17F113), pinned via `xcode-select`.
- Generation: XcodeGen 2.46.0 ✅. Schemes: `Waqar` ✅, `WaqarWidgets` ✅.
- Compilation: unsigned Debug iOS Simulator build of app + embedded widget ✅ (run 40365283229).

## F. Preserved assets
- **Protected files:** all 38 have identical SHA-256 on disk and in the git index. The icon (`46bd28d8…`) and the asset catalog are unchanged.
- **Notifications:** the 10 approved templates match verbatim across config, CSV and the Swift planner (20/20), and `حسب إعداداتك` is absent. Protected notification files were not touched.
- **App content:** the 5 tabs, 10 widget configurations, reciters, adhan voices and the gated Quran/adhkar/audio behavior are unchanged. Light-only (D8) is unchanged.

## G. Security
- **Credentials:** no secrets were read, printed or committed. The validation workflow uses only `vars.APPLE_TEAM_ID` (a non-secret variable); its value was not printed (the log shows only "set").
- **Workflow hardening:** `contents: read`, `persist-credentials: false`, actions pinned to commit SHAs (`actions/checkout` v7.0.1 `3d3c42e…`, `actions/upload-artifact` v7.0.2 `cf430e0…`), 30-minute timeout, concurrency cancel, build log retained 3 days.
- **Local git setup:** `credential.helper=store` is still absent; auth goes through GCM only.
- **Owner reminder:** rotate the GitHub token that was previously stored in plaintext, if not already done (steps in the Phase 01 report).

## Cost
- **macOS usage:** 2 runs, about 3.5 billed macOS minutes in total.
- **Free-plan quota:** macOS minutes count at a higher multiplier.
- **Triggers:** the workflow runs only on manual dispatch or on `phase-02` pushes that touch project/source files, so documentation pushes do not trigger it.
- **Billing:** no paid services, plan changes or billing changes.

## H. Remaining issues
| Severity | Issue | Component | Target |
|---|---|---|---|
| High (release) | Widget App ID `com.saudux.waqar.widgets` and App Group `group.com.saudux.waqar` not registered/verified with Apple | Apple Developer | P07/P08 (owner) |
| High (release) | No `PrivacyInfo.xcprivacy` (UserDefaults required-reason API) | app + widget | before P10 |
| Medium | Package tests (152) and simulator tests not yet run on the runner | CI | P03 |
| Medium | Feature gaps F1–F14 (notification permission persistence, manual city D10, khatma undo, iqama UI, Arabic-Indic digits, …) | app | P04–P06 |
| Low | Swift 6 concurrency warning in `WaqarLocationDriver` (X14) | app | P03/P06 |
| Low | Orientation default not yet an owner decision (X15) | Info.plist | P04 |
| Low | Release configuration not built (X16) | build | P03/P09 |
| Low | `ITSAppUsesNonExemptEncryption` undecided (X9) | Info.plist | P08 |
| Info | The validation workflow can be dispatched manually only after it reaches `main` (W8) | CI | P03 replaces it |

## I. Phase 03 readiness
**Ready.**
- The project generates deterministically.
- The app and widget compile with 0 errors on the pinned toolchain.
- The generator script and workflow pattern (pinned Xcode, pinned XcodeGen, unsigned simulator build) are ready to extend into `ios-ci.yml` with package tests, simulator tests and path filters.

## J. Owner actions
1. Review and merge the Phase 02 PR (Claude Code never merges).
2. Rotate the previously plaintext GitHub token, if not already done.
3. Approve Phase 03 when ready.

Apple registration of the widget ID and App Group is needed later (Phase 07/08) and will be requested then with exact steps.

## Next recommended owner message
`Proceed to PHASE 03` (after merging the Phase 02 PR)
