# وقار | WAQAR

Native **SwiftUI iPhone app** (Arabic-first, right-to-left, iOS 17+) for prayer times, Qur'an, adhkar and daily worship tracking, with WidgetKit widgets. It is free, with no ads, no login and no backend.

> **Status: pre-beta source.**
> - Five Arabic RTL screens follow the approved layouts and use real local state: prayer tracker, khatma confirm/undo, reading position and bookmarks.
> - Qur'an: the official KFGQPC Hafs v15.0 text and font (validated, owner-approved for the internal beta) with a reader, surah/juz' index, offline search, bookmarks and resume.
> - Adhkar: **94 bundled candidates carry owner approval D16 (2026-11-02)** and are released by the existing strict review/rights gate when the verified Qur’an corpus is available (11 entries reference that corpus). The source and distribution rights records still require independent legal/source verification before a public release. Recitation playback stays **off** until written permission exists.
> - Prayer times (Phase 06, **implemented, macOS CI pending: the Actions quota is exhausted**):
>   - Umm al-Qura in Saudi Arabia, checked against 976 days of official KACST tables; elsewhere the user chooses the method.
>   - Offline city list (GeoNames, 1683 places) and worldwide GPS, always in the location's own time zone.
>   - Iqama reminders and the ten approved notifications, with the real iOS permission.
> - CI (Xcode 26.6) requires 220 package tests and 64 iOS Simulator unit/UI tests, plus Debug and unsigned Release builds. The last green run was Phase 05 (171 / 38).
> - Widgets (Phase 07, branch `phase-07` stacked on `phase-06`, **CI pending**): the ten approved widgets on real shared data, with validated `waqar://` deep links.
> - Release prep (Phase 08, branch `phase-08` stacked on `phase-07`): privacy manifests for the app and the widget, a non-secret release-config check, and owner guides for signing ([English](docs/APPLE_SIGNING_AND_SECRETS.md), [Arabic, Windows](docs/TESTFLIGHT_SETUP_WINDOWS_AR.md)). **Owner action pending:** widget App ID, App Group, distribution certificate, two profiles, `ASC_PRIVATE_KEY`.
> - Not yet done: green macOS runs of Phases 06–08, Apple registration and signing, TestFlight. See [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md), [docs/content/CONTENT_SOURCES_REPORT.md](docs/content/CONTENT_SOURCES_REPORT.md) and the real screenshots in `docs/phases/phase-05-screenshots/`.
>
> See [docs/PHASE_STATUS.md](docs/PHASE_STATUS.md).

## Identifiers (owner-approved, do not change)

| Item | Value |
|---|---|
| App bundle ID | `com.saudux.waqar` |
| Widget extension bundle ID | `com.saudux.waqar.widgets` |
| App Group | `group.com.saudux.waqar` |
| App Store Connect record | `وقار`, SKU `WAQAR-IOS-001` (exists; never recreate) |
| GitHub repo | `saud-ux/waqar` (private) |

Since Phase 02 these identifiers are set in `project.yml`, both entitlements files and `WaqarWidgetStorage.appGroup`. `scripts/check_repo_hygiene.py` fails if a `com.example` placeholder returns. The owner reported on 2026-10-27 that the widget ID and App Group are **registered with Apple** and App Groups is enabled on both App IDs (not independently verified). The remaining signing steps are in [docs/TESTFLIGHT_SETUP_WINDOWS_AR.md](docs/TESTFLIGHT_SETUP_WINDOWS_AR.md). Check the configuration (and, with `--github`, secret names only) with:

```bash
python -X utf8 scripts/check_release_config.py
```

## Xcode project (generated, not committed)

`progressive/phase-08/WaqarXcodeStarter/project.yml` is the source of truth. The `.xcodeproj` is generated on macOS and git-ignored:

```bash
bash scripts/ci_generate_project.sh   # macOS only: pinned XcodeGen 2.46.0, validates paths/targets/IDs
```

Targets:
- `Waqar` (application, `com.saudux.waqar`) embeds `WaqarWidgets` (WidgetKit extension, `com.saudux.waqar.widgets`).
- Code shared between them lives in the `WaqarPresentationCore` package.

Settings:
- Swift 5 language mode, iOS 17.0, iPhone only, version `1.0.0` (build `1`).
- `Info.plist` and `.entitlements` files are hand-maintained; generation never rewrites them.
- Each bundle ships a `PrivacyInfo.xcprivacy` (no tracking, no collected data, declared required-reason APIs); see [docs/content/APP_PRIVACY_ASSESSMENT.md](docs/content/APP_PRIVACY_ASSESSMENT.md).

CI on GitHub: `.github/workflows/ios-ci.yml` runs on pull requests and on `main`. It uses no Apple secrets.
- A Linux job runs the static gates.
- A macOS job then runs the Swift package tests, a Debug build with iPhone-simulator unit and UI tests (`WaqarTests`, `WaqarUITests`), an unsigned Release build, and a zero-warnings gate.

## Repository layout

```
README.md                      ← you are here (single authoritative README)
START_HERE.md, 00–22_*.md      original product spec, decisions, handoff notes (Arabic/English)
WAQAR_CLAUDE_CODE_GITHUB_TESTFLIGHT_PHASED_MASTER_PROMPT.md   phased delivery contract (Phases 00–12)
config/                        approved decisions + 10 notification templates (PROTECTED)
notifications/                 notification copy CSV (PROTECTED)
branding/ editable/            C Light icon + palette (PROTECTED)
references/ ui-references/     approved visual references (PROTECTED)
ready-for-xcode/               approved AppIcon asset catalog (PROTECTED)
research/                      source and rights research, legacy starter code
progressive/phase-02 … 07      Swift packages: local state, audio catalog, adhkar, Qur'an store, audio playback, prayer/notifications
progressive/phase-08/          WaqarPresentationCore package + WaqarXcodeStarter (XcodeGen spec, app, widgets)
config/WAQAR_CONTENT_SOURCES.json  content sources, rights gates and pinned checksums of bundled content
scripts/check_repo_hygiene.py  asset/notification/secret/identifier gate (runs on Windows/macOS/Linux)
scripts/ci_generate_project.sh XcodeGen project generation + validation (macOS)
scripts/check_release_config.py  identifiers, privacy manifests, no credentials; --github: secret names only
scripts/inspect_provisioning_profile.py  offline check of a downloaded App Store profile
.github/workflows/             ios-ci.yml (static gates + macOS tests and builds; no signing)
progressive/phase-08/WaqarXcodeStarter/AppTests, AppUITests   iOS simulator unit and UI tests
docs/                          status dashboard, phase reports, decisions, gates, known issues
```

Do not move `progressive/` folders. `project.yml` references `../../phase-02` … `../../phase-07` and `../WaqarPresentationCore` by relative path.

## Protected content

`docs/ASSET_BASELINE_SHA256.json` locks 38 approved files: the icon, references, notification copy and decisions. Every phase re-verifies them:

```bash
python -X utf8 scripts/check_repo_hygiene.py
```

The 10 Arabic notification texts are used **verbatim**. For example, the iqama notification has title `إقامة صلاة {prayer_name}` and body `حان موعد الإقامة، الصلاة الصلاة.`

## Branches in flight (stacked, not merged)

The GitHub Actions quota ran out after Phase 05, so later phases wait for macOS CI on stacked branches:

```
main (Phase 05 merged)
 └─ phase-06  prayer, location, reminders      (PR #6 opens after the quota resets)
     └─ phase-07  widgets and deep links
         └─ phase-08  privacy manifests and signing prep
```

- Pushing a phase branch starts no workflow; CI runs on pull requests into `main`.
- After each PR merges, `main` is merged **into** the next branch with a normal merge commit (no rebase, no force-push).

## Working on Windows

There is no Mac in this workflow. Edit and run the Python checks on Windows; Xcode work happens in GitHub Actions. See [docs/DEVELOPMENT_ON_WINDOWS.md](docs/DEVELOPMENT_ON_WINDOWS.md).

## Delivery pipeline (phased)

Claude Code → branch + PR per phase → (Phase 03+) macOS CI without Apple secrets → owner merges to `main` → (Phase 09+) manually dispatched signed archive → (Phase 10) first **internal** TestFlight upload after owner approval. No public App Store submission without explicit owner instruction.

## Documentation

- [docs/PHASE_STATUS.md](docs/PHASE_STATUS.md): phase dashboard
- [docs/DECISIONS.md](docs/DECISIONS.md): owner decisions log
- [docs/RELEASE_GATE_MATRIX.md](docs/RELEASE_GATE_MATRIX.md): what blocks beta and public release
- [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md): defects and gaps with target phase
- [docs/DEVELOPMENT_ON_WINDOWS.md](docs/DEVELOPMENT_ON_WINDOWS.md): local setup and limits
- [docs/phases/](docs/phases/): per-phase reports with evidence
