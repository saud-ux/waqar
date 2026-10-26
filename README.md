# وقار | WAQAR

Native **SwiftUI iPhone app** (Arabic-first, right-to-left, iOS 17+) for prayer times, Qur'an, adhkar and daily worship tracking, with WidgetKit widgets. It is free, with no ads, no login and no backend.

> **Status: pre-beta source. Never built with Xcode yet.** The SwiftUI app and widget targets have not been compiled. Real builds run on GitHub-hosted macOS runners from Phase 02/03 onwards. See [docs/PHASE_STATUS.md](docs/PHASE_STATUS.md).

## Identifiers (owner-approved, do not change)

| Item | Value |
|---|---|
| App bundle ID | `com.saudux.waqar` |
| Widget extension bundle ID | `com.saudux.waqar.widgets` |
| App Group | `group.com.saudux.waqar` |
| App Store Connect record | `وقار`, SKU `WAQAR-IOS-001` (exists; never recreate) |
| GitHub repo | `saud-ux/waqar` (private) |

The source code still contains `com.example.*` placeholders. Phase 02 (bundle IDs) and Phase 07 (App Group) replace them. See [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md).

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
scripts/check_repo_hygiene.py  asset/notification/secret gate (runs on Windows/macOS/Linux)
docs/                          status dashboard, phase reports, decisions, gates, known issues
```

Do not move `progressive/` folders. `project.yml` references `../../phase-02`, `../../phase-07` and `../WaqarPresentationCore` by relative path.

## Protected content

`docs/ASSET_BASELINE_SHA256.json` locks 38 approved files: the icon, references, notification copy and decisions. Every phase re-verifies them:

```bash
python -X utf8 scripts/check_repo_hygiene.py
```

The 10 Arabic notification texts are used **verbatim**. For example, the iqama notification has title `إقامة صلاة {prayer_name}` and body `حان موعد الإقامة، الصلاة الصلاة.`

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
