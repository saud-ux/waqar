# Developing WAQAR on Windows (no Mac)

## What runs where

| Task | Windows PC | GitHub macOS runner |
|---|---|---|
| Edit Swift/docs, git, PRs | ✅ | — |
| Python preflight checks, `scripts/check_repo_hygiene.py` | ✅ | ✅ |
| `swift test` for the 7 Swift packages | ❌ no Swift toolchain installed | ✅ (Phase 03) |
| XcodeGen, `xcodebuild`, simulator, archive, TestFlight upload | ❌ impossible on Windows | ✅ (Phases 02–10) |

A Windows result never counts as an iOS build. Only a GitHub Actions run on macOS does.

## One-time setup (already done on the owner PC)

- **Git for Windows** with **Git Credential Manager** (GCM 2.9.1). The system git config uses `credential.helper=manager`, so tokens live in Windows Credential Manager (encrypted), not in a text file. Do not re-add `credential.helper store`.
- **Python 3.12** (MSYS2 UCRT build) for the preflight tools.
- No GitHub CLI is required. Claude Code uses the GCM-held credential for read-only API calls and PR creation without printing it.

## Run the local checks

From the repository root (Git Bash or MSYS2 shell):

```bash
python -X utf8 scripts/check_repo_hygiene.py
python -X utf8 progressive/phase_01_preflight.py
python -X utf8 progressive/phase_03_preflight.py
python -X utf8 progressive/phase-04/tools/check_adhkar_data.py
python -X utf8 progressive/phase-05/tools/check_no_quran_db.py
python -X utf8 progressive/phase-05/tools/test_import.py
python -X utf8 research/tools/waqar_preflight.py
```

`-X utf8` is a safety net. Since Phase 01 the scripts also read files as UTF-8 explicitly.

`progressive/phase-08/tools/validate_phase_08.py` and the `progressive/run_phase_0X_checks.sh` scripts call `swift test` / `swiftc`, so they run only where Swift exists (the runner).

## Building the Xcode project without a Mac

- **Source of truth:** `progressive/phase-08/WaqarXcodeStarter/project.yml`. Edit it on Windows; never commit a generated `.xcodeproj`, which is git-ignored.
- **Generation:** `scripts/ci_generate_project.sh` runs on macOS only. It installs pinned XcodeGen (checksum-verified), generates the project and checks targets, schemes and IDs.
- **Validation:** GitHub → Actions → **macOS validate (Phase 02)** → *Run workflow*. Starting it by hand requires the workflow file to be on `main`. Until Phase 02 is merged, it starts automatically on pushes to `phase-02` that change project/source files.
- **Cost:** each run uses roughly 5–15 macOS minutes. On the Free plan, macOS minutes count against the quota at a higher multiplier, so start runs deliberately. Documentation-only pushes don't start a run.

## Line endings and file bytes

- `.gitattributes` keeps shell scripts LF and stores `*.csv` byte-for-byte. The approved notification CSV is CRLF with a BOM, and its SHA-256 is locked.
- Never "fix" line endings or re-save protected files in an editor. `scripts/check_repo_hygiene.py` fails if their bytes change, either on disk or in the git index.

## Daily workflow

1. Owner asks Claude Code for the next phase.
2. Claude Code works on a `phase-XX` branch, runs local checks (and from Phase 03, CI) and opens a PR.
3. Owner reviews and merges the PR on GitHub. Claude Code never merges or force-pushes.
4. From Phase 09/10, signed builds are produced only by a manually dispatched, `testflight`-environment workflow on `main`.

## Costs

- The repo is private on the **GitHub Free** plan. macOS runner minutes consume the free quota much faster than Linux minutes, so macOS jobs stay manual or narrowly triggered. Check usage at GitHub → Settings → Billing and plans.
- Apple Developer membership already exists; no new costs are added without owner approval.

## Caveat: Dropbox

This clone lives inside Dropbox. Don't run git on it from two computers at the same time, and let Dropbox finish syncing before committing. A clone outside Dropbox (e.g. `C:\dev\waqar`) is safer if problems appear.
