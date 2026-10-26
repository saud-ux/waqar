# WAQAR — PHASE 01 REPORT

Status: PASS
Git commit: branch `phase-01` on top of `main@16af64f`. The commits are listed below; the final head SHA is the PR head (this file is part of it).
Branch: `phase-01` → PR into `main` (not merged; the owner merges)
GitHub repo: https://github.com/saud-ux/waqar (private, verified)
Pull Request: https://github.com/saud-ux/waqar/pull/1 (open, not merged)
CI run: NOT RUN. No workflows yet by design: CI starts in Phase 03, and the Free plan means no macOS minutes were spent
Date: 2026-10-26 · Executor: Claude Code on Windows 11

## Plan executed (Phase 01 scope only)
1. Re-verify GitHub access and repo state; preserve the existing history (`16af64f`).
2. Replace plaintext git credential storage with Git Credential Manager (owner-approved).
3. Normalize `.gitignore`, add `.gitattributes`, and set executable bits, keeping package paths intact.
4. Fix Windows-incompatible tooling; add a reproducible hygiene/secret gate.
5. Add README, DECISIONS (incl. corrected city requirement), RELEASE_GATE_MATRIX, DEVELOPMENT_ON_WINDOWS, KNOWN_ISSUES.
6. Run all applicable tests in the working copy and in fresh Windows and LF (runner-like) clones.
7. Push the branch, open a PR, verify the remote.

## Completed changes

| Commit | Summary |
|---|---|
| `395980c` | `.gitignore` (signing material, `.env`, builds/archives/IPA, generated `.xcodeproj`, SPM/Python caches, `*.zip`, local `*.sqlite`, OS/editor files); `.gitattributes`; **restored the approved notification CSV to its approved bytes** (the initial commit's `core.autocrlf` had converted CRLF→LF, so the repo copy did not match the SHA-256 baseline); exec bit on 9 shell scripts |
| `4c1c9bb` | `scripts/check_repo_hygiene.py`; explicit UTF-8 reads in `phase_03_preflight.py` and `validate_phase_08.py`; clear error when `swiftc` is missing; fixed a pre-existing **SyntaxError** in `progressive/phase-03/tools/fetch_live_catalog.py` (raw newline inside a string literal) |
| `658d340` | README, `docs/DECISIONS.md` (D1–D11), `docs/KNOWN_ISSUES.md`, `docs/RELEASE_GATE_MATRIX.md`, `docs/DEVELOPMENT_ON_WINDOWS.md`, final Phase 00 report |
| `636977d` | Locks line endings (`-text`) for all 38 protected files: a fresh Windows clone had produced CRLF copies of 13 approved text files. No content change |
| (report commit) | This report + `docs/PHASE_STATUS.md` |

**Not changed:** no Swift, `project.yml`, plist, asset, config or approved-document content. Package paths (`progressive/phase-02…08`) are intact. 201 of the 204 originally delivered files are byte-identical; the 3 that changed are the Python tools listed above.

### Security: credential migration (owner-approved account/machine change)
| Step | Result |
|---|---|
| Found | `~/.gitconfig` had `credential.helper=store`, so a plaintext `~/.git-credentials` held 2 entries: a **valid** OAuth token for `saud-ux` (scopes `repo, workflow, gist`; same fingerprint as the one GCM already stores) and a **dead** fine-grained PAT (`x-token`, HTTP 401) |
| 1 | Removed `credential.helper=store` from the user config; the system config `credential.helper=manager` (GCM 2.9.1) remains |
| 2 | Verified with GCM only, non-interactively: `git fetch` exit 0, `git ls-remote` exit 0, GitHub API `GET /repos/saud-ux/waqar` → 200 |
| 3 | Only then deleted `~/.git-credentials`; re-verified `ls-remote` exit 0 afterwards |
| Values | No token value was printed, logged, committed or sent anywhere except GitHub's own API |
| Pending owner action | **Rotate the token** that sat in plaintext (steps below) |

### Requirement update: city selection (owner instruction)
`docs/DECISIONS.md` D10 now requires a bundled offline city list covering **Saudi Arabia, the GCC countries and major international cities**, with Arabic/English normalized offline search, per-city IANA time zones, and **worldwide GPS-based calculation**. Data must come from a licensed, attributed source (e.g. GeoNames CC BY 4.0). It supersedes the Phase 00 "Saudi-only" wording. Implementation is in Phase 06.

## Tests performed (real results)

| Command / job | Environment | Result | Evidence |
|---|---|---|---|
| `python scripts/check_repo_hygiene.py` | working copy, Windows default encoding | ✅ 9/9 | 38 assets on disk + 38 in index; notifications 20/20; secret scan of 210 tracked files clean; 5 placeholder lines reported (INFO) |
| same | fresh Windows clone (`autocrlf=true`) | ✅ 9/9 | after the `-text` fix (before it: 8/9, 13 protected files CRLF-converted) |
| same | fresh LF clone (`autocrlf=false`, `eol=lf`, runner-like) | ✅ 9/9 | |
| `progressive/phase_01_preflight.py` | all 3 | ✅ 36/36 | |
| `progressive/phase_03_preflight.py` | all 3, **no `-X utf8` needed now** | ✅ 32/32 | crashed on Windows in Phase 00; fixed |
| `progressive/phase-04/tools/check_adhkar_data.py` | all 3 | ✅ PASS | 34 candidates / 18 categories / 0 released |
| `progressive/phase-05/tools/check_no_quran_db.py` | all 3 | ✅ PASS | |
| `progressive/phase-05/tools/test_import.py` | all 3 | ✅ 13/13 unittest OK | |
| `research/tools/waqar_preflight.py` | all 3 | ✅ PASS | |
| `progressive/phase-08/tools/validate_phase_08.py` | working copy | ❌ FAIL (expected on Windows) | "PyYAML missing" and "swiftc not found". This needs a Swift toolchain; it runs on the runner from Phase 02/03 |
| Hygiene detector self-test (synthetic strings in memory) | Windows | ✅ | PEM key, `gho_`, `github_pat_`, AWS key and p12 password detected; Arabic text not flagged; Swift literal parser OK |
| Python syntax (`ast.parse`) all tracked `.py` | LF clone | ✅ 10/10 | `fetch_live_catalog.py` failed in Phase 01 before the fix |
| `bash -n` all tracked `.sh` | LF clone | ✅ 9/9 | all LF, all mode 100755 |
| JSON / plist parse, all tracked | LF clone | ✅ 29/29 JSON, 2/2 plist | |
| Delivered-file integrity vs Phase 00 manifest | `git show phase-01:<path>` | ✅ 201/204 identical | only the 3 intended tooling fixes differ |
| Remote verification after push (GitHub API + `ls-remote`) | GitHub | ✅ | remote `phase-01` head = local head; 217/217 files identical (blob SHAs); shell scripts `100755` on GitHub; `main` still at `16af64f` (unchanged); repo private |
| `swift test` (7 packages, 152 cases) | — | ⛔ NOT RUN | no Swift toolchain on Windows. **Not claimed.** Runner, Phase 03 |
| XcodeGen / `xcodebuild` / simulator | — | ⛔ NOT RUN | **No Xcode build has ever been performed.** Phases 02–03 on macOS |

## Approved assets / decisions
- SHA256 comparison: **PASS**, 38/38, on disk, in the git index and in both fresh clones
- Notifications: **EXACT MATCH**, 10 templates / 20 strings (config = CSV = Swift planner); no forbidden iqama wording
- Brand icon: **UNCHANGED** (`46bd28d8…`, three copies identical)
- Identifiers recorded: app `com.saudux.waqar`, widgets `com.saudux.waqar.widgets`, App Group `group.com.saudux.waqar`. They are still placeholders in code and get replaced in Phases 02/07 (KNOWN_ISSUES X3/X5)

## Repository settings (verified, not changed)
- Private ✅. Default branch `main`. Environment `testflight` limited to `main`. Secrets `ASC_KEY_ID`, `ASC_ISSUER_ID` and variables `APPLE_TEAM_ID`, `APP_BUNDLE_ID` are present.
- Branch protection / rulesets: **not available for private repos on the GitHub Free plan**. Not enabled, and no upgrade made (D3). PR-per-phase discipline (D7) is used instead.

## Remaining blockers and owner actions
1. **Review and merge the Phase 01 PR** on GitHub. Claude Code does not merge.
2. **Rotate the GitHub token** that was stored in plaintext. Do this after merging or right away; nothing in the repo depends on it:
   1. github.com → Settings → Applications → **Authorized OAuth Apps** → **Git Credential Manager** → **Revoke**.
   2. On this PC, open Windows **Credential Manager** → Windows Credentials → remove `git:https://github.com`.
   3. Run any `git fetch` in the repo. GCM opens a browser sign-in; approve it. The new token is stored encrypted by GCM.
   4. Optional: at github.com → Settings → Developer settings → Fine-grained tokens, delete any old expired token (the dead `x-token` PAT).
3. Everything else in `docs/KNOWN_ISSUES.md` is scheduled for later phases; none blocks Phase 01. The first Phase 02 item is X1: `project.yml` references a `Shared/` folder that does not exist, which will stop XcodeGen.
4. Minor: the Claude desktop app could not attach PR #1 to its PR bar because the GitHub CLI (`gh`) is not installed. The PR itself is unaffected.

## Cost / security changes
- **Cost:** none. No workflows, no runner minutes, no paid features, no new services.
- **Security:**
  - Plaintext credential file removed; auth now goes through GCM (encrypted Windows Credential Manager).
  - `.gitignore` blocks signing material and `.env` files.
  - A repeatable secret scan was added.
  - Token rotation is pending (owner).

## Phase exit gate
- **PASS.**
  - The private repo is accessible and verified.
  - Source paths are valid and unchanged.
  - No secrets or compiled caches are committed (scan clean; ignore rules in place).
  - Protected bytes are exact on every OS (38/38).
  - The working tree was clean before this report commit.
  - The remote branch head was verified against the local commit after push (see PR).
- Phase 02 must not start until the owner approves it.

## Next recommended owner message
`Proceed to PHASE 02` (after merging the Phase 01 PR)
