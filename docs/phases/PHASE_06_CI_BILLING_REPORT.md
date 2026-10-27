# Phase 06: CI and billing limitation report

**Status:** `MACOS CI PENDING — ACTIONS QUOTA EXHAUSTED` (owner report, 2026-10-27).
No workflow was triggered, re-run or dispatched in Phase 06. The GitHub API showed **0 runs** for branch
`phase-06` after each push.

## Why pushing `phase-06` is safe

`.github/workflows/ios-ci.yml` (the only workflow) triggers on:

- `pull_request` into `main`, except docs-only changes;
- ~~`push` to `main`, except docs-only changes;~~ removed 2026-10-27 (owner decision): merging a tested PR no longer starts a second full run;
- `workflow_dispatch` (manual).

A push to `phase-06` matches none of these. **Opening the Phase 06 PR would trigger it**, so the PR has not been opened.

## Account usage

- **Not readable:** the billing endpoints (`/users/saud-ux/settings/billing/…`) return **404** for the token on this
  machine, which lacks billing scope. No usage figure is invented here.
- **Where to check:** the owner can see usage at GitHub → Settings → Billing and plans → Usage.
- **Reset:** GitHub's documentation says included minutes "reset to the full amount at the start of each billing cycle".

## Measured cost of one full run (Phase 05 data)

| Phase 05 run | Linux static job | macOS job | Result |
|---|---|---|---|
| 40393311698 | 0.5 min | 9.9 min | failed at link time |
| 40395144950 | 0.4 min | 21.9 min | test failures |
| 40399283817 | 0.4 min | 22.0 min | 1 test failure |
| 40402709754 | 0.6 min | 20.1 min | pass |
| 40406057388 | 0.6 min | 25.6 min | pass |

**What Phase 06 adds:**
- 37 package tests (fast);
- 16 iOS unit tests, about 1 minute together (976 days × 4 Adhan calculations, and a pass over the 6,236 verses);
- 5 UI tests, about 3–5 minutes (the previous 13 UI tests took 442 s).

**Estimated full Phase 06 run:** about 1 min Linux + **27–32 min macOS**. This is an estimate, not a measurement.

## Runs likely needed

None of the Phase 06 Swift code has been compiled. Phase 05 needed 5 runs for a smaller change. A realistic
expectation for Phase 06:

| Scenario | Runs | macOS minutes (estimate) |
|---|---|---|
| Best case: compiles, all tests pass | 1 | ~30 |
| Typical: 1–2 rounds of compile or test fixes, then final | 3 | ~60–90 (failing runs often stop early, ~10–22 min) |
| Pessimistic | 5 | ~110–140 |

Every run is one workflow run with two jobs: Linux static, then macOS. It cannot usefully be split further, because
the final acceptance run must execute the whole suite. Fix rounds stay on one PR, and the workflow's concurrency
setting cancels superseded runs.

## If the owner chooses paid usage (do not enable without explicit authorization)

GitHub's published rates (docs.github.com, "Actions runner pricing", read 2026-10-27):

- macOS 3/4-core: **$0.062 per minute**;
- Linux 2-core: **$0.006 per minute**;
- each job is rounded up to whole minutes.

The fetched pages do not state how macOS minutes count against included minutes, so that is not assumed here.

| Scenario | macOS (min × $0.062) | Linux | Approx. total |
|---|---|---|---|
| 1 run | 31 × 0.062 = $1.92 | $0.01 | **≈ $1.9** |
| 3 runs | ~90 × 0.062 = $5.58 | $0.02 | **≈ $5.6** |
| 5 runs | ~140 × 0.062 = $8.68 | $0.03 | **≈ $8.7** |

A tightly capped budget of about **$10** would cover the pessimistic case. The decision is the owner's; nothing was
changed in billing.

## Options

1. **Wait for the quota reset** (no cost). Then open the Phase 06 PR, which starts the full run.
2. **Capped paid budget** (owner action in GitHub billing settings), then open the PR.
3. The repository was **not** made public, and no third-party CI was configured, as instructed. A Windows
   self-hosted runner cannot build iOS apps.

## Proposed cost controls (not applied: they change trigger policy, so the owner decides)

| Proposal | Effect | Trade-off |
|---|---|---|
| Skip both jobs for **draft** PRs (`if: github.event.pull_request.draft == false`) and run on `ready_for_review` | A phase PR can be opened and reviewed as a draft at no cost; CI runs once when marked ready | One extra click |
| Add `paths-ignore` for `progressive/**/reference/**` and `docs/content/**` | Data and report refreshes don't start macOS jobs | None: those files are validated by the cheap static job or not compiled |
| A `workflow_dispatch` input to run UI tests only on demand during fix rounds, with a full run required before merge | Fix rounds about 8 min shorter | Requires discipline; the final run stays complete |
| Keep concurrency cancellation, already present | Superseded runs stop | — |

Every proposal is reversible in one commit. None of them lowers the test-count gates or skips assertions.
