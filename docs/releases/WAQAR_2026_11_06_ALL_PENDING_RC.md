# WAQAR consolidated TestFlight release candidate — 6 Nov 2026

Source: nine open PRs #33, #36, #37, #38, #39, #40, #41, #42, #43.

This release branch combines:
- Recitation audio index, approved reciter photos and player (#33).
- Lock-screen widget fixes (#36), plus the independent seventeenth interactive prayer widget (#39).
- Owner-approved Home (#37), followed by native nearby mosque discovery (#38).
- Adhkar review/rights transparency (#40), together with wordings, counting, page transitions and automatic after-prayer selection (#42).
- Quran reading-dashboard design without prayer-time duplication (#41).
- Owner-approved prayer-settings redesign (#43).

## Integration
Changes from stacked #38 are selected after #37, and changes from stacked #39 are selected after #36.
The consolidated UI test file is reconciled from these branches with the Quran, Adhkar and Settings tests.
Decision numbering collision resolved: D42 Home, D43 interactive prayer widget, D44 Settings.

## Go/no-go
The owner gave permission to build and upload a consolidated TestFlight candidate.
The repository requires: (1) successful Linux checks + Swift package/iOS CI on the integration PR,
(2) merge only the tested branch, (3) manually authorized signed archive from main,
(4) a release-pinned upload to TestFlight, not an accidental rerun of 10.1.

Do not assume tests have passed before GitHub reports them. Never reuse old signed IPA 10.1 for new source.
