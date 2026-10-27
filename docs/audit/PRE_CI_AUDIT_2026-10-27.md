# WAQAR pre-CI audit: Phases 06, 07, 08 (2026-10-27)

> **Status update, 2026-10-27 (owner approved):**
> - **C1 fixed** on `phase-06` (`e990eda`).
> - **C2 fixed** on `phase-08` (`13f70c0`).
> - The `push: main` trigger is removed (`e990eda`).
> - `phase-06` was merged into `phase-07` (`0898a8e`), then into `phase-08` (`1850465`), as merge commits with no rebase.
> - Still **not compiled on macOS**. The two `.patch` files here are kept as a record of what was applied.

**Scope:** static review of `phase-06` (70d81a2), `phase-07` (b945442) and `phase-08` (6d939de, includes two
docs commits pushed at 08:41 and 14:29 UTC today). Nothing was compiled on macOS, no workflow ran, no PR was opened,
nothing was pushed or merged. **No phase is PASS.** Every "confirmed" finding below is proven by reading the code
plus a reproduction that ran on Windows (Python, bash), not by Xcode.

## 0. Status conflict to resolve first

The owner's message says no matching private key is confirmed. The repository says otherwise:
`docs/phases/PHASE_08_REPORT.md` section N (commit 6d939de, 14:29 UTC today, another Claude session) records the
existing certificate (expires 2027-10-04, SHA-1 `D2:50:2B:…:DE:1B`) as **reused after its key matched**, the `.p12` as
built, both App Store profiles as `RESULT: OK`, and all 7 secret names as present. Those records were left unchanged.
If section N is wrong, say so and it will be corrected. Otherwise the Windows signing work is done.

The four items in the message (widget App ID, App Group, App Groups on both IDs, `ASC_PRIVATE_KEY`) are already recorded
as **owner reported done**. The profiles then confirmed the IDs and group at the metadata level. No docs edit was needed.

## 1. Confirmed defects (would fail CI)

| # | Phase | Where | Defect | Effect | Fix |
|---|---|---|---|---|---|
| C1 | **06** | `App/Services/WaqarAdhanSwiftAdapter.swift` `dependsOnHighLatitudeRule` | Flags "high-latitude approximation" whenever the three Adhan rules disagree. In Saudi summers the *seventh of the night* limit (night/7 ≈ 86–89 min) binds, because Fajr at 18.5° is 90–95 min before sunrise, even though the active (recommended) rule does not. | `PrayerAdapterOnDeviceTests.testSaudiCitiesAreNotHighLatitudeApproximations` fails, and `UmmAlQuraOfficialTimetableTests` fails on **150 of 976** rows (all of June for Riyadh, Madinah, Dammam, Tabuk, Hail). Users in Saudi Arabia would see a false "approximate" notice from about May to July. Times themselves are correct. | `fix-P06-high-latitude-flag.patch`: count only the **active** rule (compare with middle-of-the-night, the loosest limit), plus "no twilight time at all". One test added. Port result: 0 Saudi rows flagged, London still flagged, Riyadh with a user-chosen seventh rule flagged (correct). |
| C2 | **08** | `scripts/ci_generate_project.sh` line 68 | A literal `\n` (backslash-n) instead of a line continuation in `for plist in …`. Bash reads it as an extra item `n`. | `plutil -lint …/n` fails, so `Invalid property list: n` stops the **Generate Xcode project** step on every Phase 08 run, before any build. Reproduced locally. | `fix-P08-generator-loop.patch`: real `\` + newline. Verified: loop lists the 6 files, `bash -n` OK. |

How C1 was proven: Adhan 1.5.0's `PrayerTimes` and astronomy code (fetched from the 1.5.0 tag) was ported to Python
and checked against the bundled official KACST fixture: Fajr within ±1 min on 976/976 rows, all six times within ±1 min
on 99.91% (worst 2 min). So the timetable test's numeric limits are expected to pass, and only the flag assertion fails.
The port is evidence, not a substitute for the macOS run.

Both patches apply cleanly (`git apply --check`). The P06 files are untouched in 07 and 08, so merging `phase-06` →
`phase-07` → `phase-08` (merge commits, no rebase) carries C1 forward without conflicts.

## 2. Suspected risks (not proven; check in CI or on device)

| # | Phase | Risk | Likelihood | Note |
|---|---|---|---|---|
| S1 | 07 | Cold launch from the *Resume Quran* widget: `onOpenURL` can run before `loadPersistedData()` loads the reading position, so `waqar://quran/resume` opens the Quran tab but not the reader. | Medium | No UI test covers resume. Fix later: keep a pending resume in `WaqarRouter` and resolve it once state is loaded. |
| S2 | 06 | Isha after local midnight (high latitudes, or a user-chosen rule such as middle of the night in summer) fails `WaqarPrayerDay`'s same-day check, so the whole day is "unavailable" and the message says the sun does not rise or set. | Low for Saudi beta | Outside KSA only. Document it, or allow Isha up to next-day Fajr later. |
| S3 | 07 | Widgets and notifications cover about 2.5–3 days. If the app is not opened, widgets show "المواقيت غير محدّثة" and reminders stop. | Certain (by design) | Honest empty state. Mention it in TestFlight notes. |
| S4 | 06 | Zero-warnings gate: any new Swift 6.x diagnostic in Swift 5 mode fails CI. `CLGeocoder` is deprecated in the iOS 26 SDK, but no warning is expected with a 17.0 deployment target. | Low–medium | First run will tell. Do not lower the gate. |
| S5 | 06 | `CLGeocoder()` is not retained during the request. | Low | Common pattern that works in practice. |
| S6 | 06 | First `scenePhase == .active` can run before `loadPersistedData()` finishes; a later `restorePlace()` may briefly show *last known* again. | Low | Cosmetic. |
| S7 | 06 | `Task.sleep` boundary timer does not advance while the device sleeps. | Covered | `refreshWhenOpened()` recomputes on foreground. |
| S8 | 07/08 | Unsigned Simulator builds have no shared App Group container, so widgets show the empty state there. | Expected | Real check is on device after Phase 09 signing. |

Reviewed with no defect found: Adhan 1.5.0 API use (`madhab`, optional `highLatitudeRule`, `rounding = .none`,
`turkey`/`tehran` exist), iOS 17 APIs (two-argument `onChange`, `navigationDestination(item:)`, `containerBackground`,
`#Preview(as:)`), main-actor isolation of session/driver/notification adapter (same pattern compiled warning-free in
Phase 05), XcodeGen membership (tests compile the adapter, snapshot builder, driver and RTL field and bundle the
city list and KACST CSV; the widget links only `WaqarPresentationCore`), widget timelines (entries at each prayer,
30 min before, local midnights in the place's zone, 24-entry cap, 6-hour fallback reload), `waqar://` scheme registered,
deep-link parser hardening, App Group JSON (optional schema-2 fields, old snapshots still decode), test-count gates
(phase-06: 208/59, phase-07 and phase-08: 220/64 — exactly the number of test methods; the added test keeps `≥` true).
The Linux static checks were run locally on `phase-08`: hygiene 15/15, release config 33/33, preflights all PASS
(the PyYAML + `swiftc -parse` step was not run here).

## 3. Widget ↔ prayer integration (Phase 07 on Phase 06)

- Widgets use only the app's computed days (`WaqarPrayerDay` from the Adhan adapter), written as absolute instants
  with the **place's IANA zone**. All widget clocks use that zone. Without a zone no clock is shown.
- "Next prayer" switches at each stored prayer time without the app; local midnight entries move "today" and reset
  "performed". `performedLocalDay` is compared in the place's zone.
- The snapshot is rewritten only when content changes (savedAt ignored), so `reloadAllTimelines()` stays within budget.
- The Ramadan Isha rule, manual city and offline time zone all flow through `recalculate()` → `applyDays()` →
  `publishWidgetSnapshot()`. No path writes invented times.
- After C1 is fixed, nothing in Phase 07 depends on the wrong flag (widgets do not show it).

## 4. Privacy and compliance (no declaration submitted)

- **App manifest:** UserDefaults `CA92.1` (app-only) + `1C8F.1` (App Group), FileTimestamp `C617.1`
  (`attributesOfItem` in the gated offline-audio code). **Widget manifest:** UserDefaults `1C8F.1`. Tracking false,
  no domains, no collected types. These match the code. No disk-space, boot-time or keyboard APIs are used.
- **Location:** coordinates go only to Apple's `CLGeocoder` (an Apple service) and are stored on device, rounded to about
  1 km, one record, no history. Nothing is sent to a WAQAR server (none exists). "Data Not Collected" (owner decision)
  is consistent with Apple's definition. The conservative alternative (Coarse Location, not linked, App Functionality)
  remains documented.
- **Third-party network:** none active. The MP3Quran catalog client exists in a package but the app reads the bundled
  snapshot only. Streaming and downloads stay gated off. Source links open Safari on tap. **Re-assess before audio is
  enabled.**
- **Export compliance:** no CryptoKit, CommonCrypto or custom crypto; only Apple's HTTPS. Exempt is correct; owner
  approved `ITSAppUsesNonExemptEncryption = NO` for Phase 09 (not added yet).
- **Still needed before external testing:** a privacy policy URL in App Store Connect, and the owner entering the App
  Privacy answer there (not done by Claude).

## 5. Apple signing readiness

| Item | State |
|---|---|
| App ID `com.saudux.waqar`, widget ID `com.saudux.waqar.widgets`, App Group, App Groups on both | Owner reported done; confirmed by both profiles (metadata) |
| Distribution certificate + private key | Existing certificate reused, key matched (repo section N) |
| `.p12` (SHA1-3DES, SHA1 MAC, macOS-importable) | Built and stored outside the repo (repo section N) |
| 2 App Store profiles, same certificate, App Group, no push | `inspect_provisioning_profile.py` OK (repo section N) |
| 7 secret names (3 repository, 4 `testflight` environment) | Present per owner screenshot; scripted names check not yet run |
| Manual signing plan | Sound: temporary keychain, per-target `PROVISIONING_PROFILE_SPECIFIER` (never a global one on the command line, which would also hit the widget and packages), ExportOptions mapping both IDs, always delete keychain |
| `ITSAppUsesNonExemptEncryption = NO` | Approved, to add in Phase 09 |
| Duplicate "WAQAR Widgets App Store" profile in the portal | Harmless; removal is the owner's choice |

**Windows procedure, if section N is ever found wrong** (all local, nothing revoked; OpenSSL from Git for Windows,
`C:\Program Files\Git\usr\bin\openssl.exe`; work in a private folder outside the repo and Dropbox):

```powershell
# 1. Look for candidate keys (names only, no key material printed)
Get-ChildItem $HOME -Recurse -Force -ErrorAction SilentlyContinue -Include *.p12,*.pfx,*.key,*.pem,*.certSigningRequest | Select FullName,LastWriteTime
Get-ChildItem Cert:\CurrentUser\My | Where Subject -like '*Apple Distribution*' | Select Subject,NotAfter,Thumbprint,HasPrivateKey
```

```bash
# 2. Prove a match: the two hashes must be identical
openssl x509 -inform DER -in distribution.cer -noout -pubkey | openssl sha256
openssl pkey -in candidate.key -pubout | openssl sha256
# 3. No match anywhere: new key + CSR (does not touch the existing certificates)
openssl genrsa -out waqar_distribution.key 2048
openssl req -new -key waqar_distribution.key -out waqar.certSigningRequest -subj "/emailAddress=<Apple ID email>/CN=<your name>/C=SA"
#    Upload the CSR: Certificates → + → Apple Distribution. If Apple refuses because of the certificate limit, stop and
#    decide; never revoke without a decision. Then download distribution.cer and:
openssl x509 -inform DER -in distribution.cer -out distribution.pem
openssl pkcs12 -export -inkey waqar_distribution.key -in distribution.pem -out waqar_distribution.p12 -name "WAQAR Apple Distribution" -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1
openssl pkcs12 -in waqar_distribution.p12 -info -noout   # expect pbeWithSHA1And3-KeyTripleDES-CBC, MAC sha1
```

A new certificate also means two new profiles and replacing the four `testflight` secrets. Full steps:
`docs/APPLE_SIGNING_AND_SECRETS.md` sections 6, 6a and 7.

## 6. GitHub Actions plan (nothing dispatched)

Budget: GitHub bills macOS at **10×** against the Free plan's 2,000 minutes. So about **200 macOS minutes** a month,
roughly 6 full runs (Phase 05 runs took 20–26 macOS minutes; Phase 06+ is estimated at 27–32).

**Biggest waste today:** `push: branches: [main]` runs the full suite again after each merge, although the PR run already
tested the same merge result. That is 3 extra runs (~90 macOS min, ~900 billed) across Phases 06–08.

Proposals (owner decides; none weakens a test, gate or assertion):

| Proposal | Saves | Trade-off |
|---|---|---|
| Remove the `push: main` trigger, keep `pull_request` + `workflow_dispatch`; merge only when the PR is up to date with `main` | ~30 macOS min per merge | main is not re-tested after merge (the PR already tested the merge commit) |
| Skip both jobs on **draft** PRs; run on `ready_for_review` | Every accidental early run | One click |
| Cache `build/SourcePackages` and the XcodeGen zip (`actions/cache`) | ~1–2 min per run | Cache storage (small) |
| Apply C1 and C2 **before** the first run | At least 2 failing runs (~40–60 macOS min) | — |
| `paths-ignore` for `progressive/**/reference/**` and `docs/content/**` (from the Phase 06 billing report) | Data-only refreshes | None |

**Order (stacked dependency kept, merge commits, no rebase):**
1. After the reset (about 2026-11-01) and the owner's OK: commit C1 on `phase-06`, merge `phase-06` → `phase-07` →
   `phase-08`, commit C2 on `phase-08`, push all three (pushes to phase branches start no workflow).
2. Open PR #6 `phase-06` → `main` (one run). Fix rounds stay on that PR. Owner merges.
3. Merge `main` into `phase-07`, open PR #7 (one run). Owner merges.
4. Merge `main` into `phase-08`, open PR #8 (one run). Owner merges.
5. Best case 3 runs (~95 macOS min ≈ 950 billed) with the push trigger removed, 6 runs with it kept. A typical case
   with one fix round per phase fits only with the trigger removed.

## 7. Required fixes by phase

| Phase | Before its CI run | Later (not blocking CI) |
|---|---|---|
| 06 | **C1** (patch ready) | S2 docs note; S5/S6 optional |
| 07 | none | S1 (cold-launch resume), S3 TestFlight note |
| 08 | **C2** (patch ready) | Scripted names check (needs a token with secret-metadata read, on the PC) |

## 8. Owner tasks

**Windows:** none required if section N is right. Optional: run
`python -X utf8 scripts/check_release_config.py --github` with a token that can read secret names.

**iPhone:**
1. Confirm whether section N (key found and matched) is right.
2. Approve committing C1/C2 and the merge-forward (Claude does the git work).
3. Decide on the trigger proposals (at least removing `push: main`).
4. After about 2026-11-01, check GitHub → Settings → Billing → Usage shows the reset, then give the OK for PR #6.
5. Before external testing: privacy policy URL and the App Privacy answer in App Store Connect.

## 9. Phase 09 readiness

- **Signing inputs:** ready at metadata level (section N). Phase 09's signed archive is the first real proof.
- **Code:** with C1 and C2 applied, no other blocker found by reading. First-run pass chance for each of 06/07/08 is
  moderate (none of this Swift has been compiled; Phase 05 needed 5 runs).
- **Blocked on:** green CI for 06, 07 and 08, merged in order, then the owner's explicit go-ahead.
- **Estimate:** about 1–2 weeks after the reset if each phase needs at most one fix round. Not ready to start now.
