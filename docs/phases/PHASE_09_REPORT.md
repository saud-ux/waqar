# WAQAR — PHASE 09 REPORT

Secure signed archive and App Store `.ipa` in GitHub Actions. No TestFlight upload.

## A. Status

**ENGINEERING IMPLEMENTED — SIGNED RUN PENDING.**

| Part | Status |
|---|---|
| `testflight.yml`, signing scripts, Info.plist changes | Implemented on branch `phase-09`; checked locally (below) |
| macOS CI for the branch (its PR run) | **Pending**: the PR opens when the Actions budget allows (free quota renews 2026-11-01) |
| Signed archive and `.ipa` in Actions | **Pending**: runs by hand on `main` after the PR merges |
| Phase 09 PASS gate | **Not met** until Actions produces and verifies a signed App Store `.ipa` with the signed widget |

- No upload to TestFlight, no App Store Connect change, no Apple account change.
- No secret was read; the workflow only receives the four signing secrets inside the `testflight` environment.

## B. Workflow: `.github/workflows/testflight.yml`

| Job | Runner | What it does |
|---|---|---|
| `verify` | Linux | `main` only. Hygiene and release-config checks; `scripts/verify_ci_passed.py` walks back from the commit and requires a green `ios-ci.yml` run on its code (the merged PR's run, or a manual run on that commit), with only `docs/**` / `README.md` changed since. Uses `actions: read` and `pull-requests: read`, no secret |
| `archive` | macOS 26, Xcode 26.6 | `main` only, `testflight` environment, after `verify`. Generates the project; imports the `.p12` into a temporary keychain (random password, WWDR G3/G6 intermediates, decoded `.p12` deleted at once); checks and installs both profiles; signed Release archive; App Store export; `.ipa` verification; private `.ipa` artifact for 3 days; always deletes the keychain, profiles and decoded files |

**Trigger:** `workflow_dispatch` only. No push, PR or schedule trigger, and no upload step. `check_release_config.py`
enforces all of this and fails if it changes.

**Per-target manual signing without changing the project:** `scripts/ci_signing.py profiles` writes a temporary
`signing.xcconfig`:
- `CODE_SIGN_STYLE = Manual`, the Apple Distribution identity, team `N2KXQ7MVY3`;
- `PROVISIONING_PROFILE_SPECIFIER = $(WAQAR_PROFILE_$(PRODUCT_BUNDLE_IDENTIFIER:c99extidentifier))`, so the app and the
  widget each pick their own profile by UUID and the Swift package targets get none;
- the build number.

`project.yml` keeps `CODE_SIGN_STYLE: Automatic`, so the unsigned CI builds are unchanged.

**Build number:** `<run number>.<attempt>`, unique and increasing for every attempt, reruns included.

**Verification (`scripts/ci_signing.py verify-ipa`):** for the app and `PlugIns/WaqarWidgets.appex`:
- `codesign --verify --strict --deep`;
- Apple Distribution authority and team;
- entitlements: application identifier, App Group, `get-task-allow` false, `beta-reports-active`, no push;
- the embedded profile UUID trusts the signing identity;
- bundle IDs, `1.0.0` and the build number;
- privacy manifests.

For the app only:
- `ITSAppUsesNonExemptEncryption = NO`;
- portrait only and `UIRequiresFullScreen`;
- primary icon and `Assets.car`.

## C. App changes (owner decisions)

| Change | Decision |
|---|---|
| `ITSAppUsesNonExemptEncryption = NO` in `App/Info.plist` | X9, approved 2026-10-27: only Apple's OS-provided TLS |
| Portrait only, plus `UIRequiresFullScreen` | D13, 2026-10-31: the app stays upright when the iPhone rotates. This also clears the Xcode orientation warning seen on 2026-10-29 |

No Swift source, notification text, religious content, identifier or asset changed.

## D. Local validation (Linux, 2026-10-31)

| Check | Result |
|---|---|
| `check_release_config.py` | 44/44, including 8 new `testflight.yml` rules and 3 new Info.plist rules |
| Negative tests of the `testflight.yml` rules (push trigger, upload step, extra secret, missing `main` guard, missing environment) | All 5 detected |
| `verify_ci_passed.py` on real GitHub data | `main`@07f8f07 passes through PR #6's green run 40853261574; `13f70c0` (code, never CI-tested alone) is refused |
| `ci_signing.py profiles` with stand-in `security` and synthetic profiles | Writes the xcconfig, ExportOptions.plist and env, and installs the profiles; a profile that does not trust the identity is refused |
| `ci_signing.py verify-ipa` on a synthetic `.ipa` with stand-in `codesign` | `RESULT: OK`; a wrong build number is refused |
| `check_repo_hygiene.py`; YAML parse; `py_compile` | Pass |
| Real `security`, `codesign`, `xcodebuild archive`/`-exportArchive` | **NOT RUN**: needs the macOS runner (section A) |

## E. Next steps

1. Open the `phase-09` PR into `main` when the budget allows; its iOS CI must pass, then merge with owner approval.
2. Run **TestFlight archive** by hand on `main` (Actions → TestFlight archive → Run workflow). Expected cost: about
   5–6 macOS minutes per attempt.
3. A green run with `RESULT: OK` from `verify-ipa` meets the Phase 09 gate and moves Phase 08 signing to PASS.
4. Phase 10 (the first TestFlight upload) needs a separate owner approval.
