# WAQAR — PHASE 08 REPORT

Apple Developer setup, App Groups, code signing, privacy compliance and TestFlight readiness.

## A. Status

**PREPARATION COMPLETE — OWNER ACTION PENDING.**

| Part | Status |
|---|---|
| Repository configuration (privacy manifests, project wiring, CI checks) | **ENGINEERING IMPLEMENTED — CI PENDING** (Actions quota exhausted; nothing built on macOS) |
| Secrets and variables | **All 7 secret names present** (2026-10-27, owner screenshot of the Actions secrets page; values never shown). The scripted names check could not run from the Claude session (HTTP 403). See section N |
| Apple registrations, certificate, profiles | **VERIFIED (metadata)**, 2026-10-27 (section N): matching key found, `.p12` built, both App Store profiles pass `inspect_provisioning_profile.py` with the `.p12` certificate. PASS still needs the Phase 09 signed archive |
| Phase 08 PASS gate | **Not met.** It needs verified registrations, signing credentials and profiles |

- No PR was opened, no workflow ran, nothing was merged, built, archived or uploaded.
- No Apple account change was made.
- Phase 09 was not started.

## B. Branches and CI safety

```
main (fcf9cd6, Phase 05 merged)
 └─ phase-06 (70d81a2, CI pending, no PR)
     └─ phase-07 (b945442, CI pending, no PR)
         └─ phase-08 (this phase)
```

- **Why stacked:** Phase 08 configures files that Phase 06/07 changed (`project.yml`, widget storage), so it builds on
  `phase-07`.
- **Later integration:** same rule as Phase 07, section B. After each PR merges, merge `main` into the next branch with
  a normal merge commit. No rebase, no force-push.
- **Push check:** `ios-ci.yml` runs only on PRs into `main`, pushes to `main` and manual dispatch. After pushing
  `phase-08` (78a3e76) on 2026-10-27:
  - Actions runs stayed at **15**, the latest still the 2026-10-26 run;
  - **0** runs on `phase-08`;
  - **0** open PRs.

## C. Inspection findings

| Item | Finding |
|---|---|
| Bundle IDs | `com.saudux.waqar`, `com.saudux.waqar.widgets` (widget is prefixed by the app ID) in `project.yml`; both Info.plists take `CFBundleIdentifier` from the build setting |
| Team | `DEVELOPMENT_TEAM: ${WAQAR_DEVELOPMENT_TEAM}`, filled from variable `APPLE_TEAM_ID` (= `N2KXQ7MVY3`, checked) |
| Entitlements | Each target has exactly one key: App Groups = [`group.com.saudux.waqar`]. No Push Notifications |
| Shared storage | `WaqarWidgetStorage.appGroup = "group.com.saudux.waqar"`, key `waqar.widget.snapshot.v1` |
| Signing style | `CODE_SIGN_STYLE: Automatic`, unsigned in CI (`CODE_SIGNING_ALLOWED=NO`). Kept; Phase 09 adds manual Release signing |
| Info.plist | Two approved Arabic location strings; no `UIBackgroundModes`; no `ITSAppUsesNonExemptEncryption`; no tracking prompt |
| Credential files | None in the tree and none anywhere in Git history; `.gitignore` covers all signing file types |
| Workflows | One (`ios-ci.yml`): read-only token, no secrets, no archive/export/upload step |
| `testflight` environment | Exists; deployments from `main` only; no environment secrets yet; required reviewers unavailable (Free plan, private repo) |

## D. Privacy manifests and required-reason APIs

New files:
- `App/PrivacyInfo.xcprivacy` (app)
- `Widgets/PrivacyInfo.xcprivacy` (widget)

**Contents:**
- `NSPrivacyTracking` false, no tracking domains, no collected data types.
- Reason codes were confirmed against Apple's `NSPrivacyAccessedAPITypeReasons` documentation (its JSON source, read on
  2026-10-27).

| API category | Used where | App | Widget |
|---|---|---|---|
| UserDefaults | `UserDefaults.standard` and `@AppStorage` (app-only settings); App Group snapshot (app writes, widget reads) | `CA92.1`, `1C8F.1` | `1C8F.1` |
| File timestamp | `attributesOfItem` → `.size` in `WaqarAudioPlaybackCore` `OfflineLibrary` (app container; download path gated off, but the package is linked) | `C617.1` | — |
| System boot time, disk space, active keyboards | not used (scanned) | — | — |

**Wiring:**
- `project.yml` lists each manifest once with `buildPhase: resources` and excludes it from the folder source, so it
  can't be copied twice or missed.
- `ci_generate_project.sh` requires and lints both files.
- `ios-ci.yml` gains a step that fails if either manifest is missing from the Release `Waqar.app` or
  `PlugIns/WaqarWidgets.appex`. **NOT RUN yet** (CI pending).

## E. Signing method, secrets and variables

**Decision: manual signing.**
- An Apple Distribution `.p12` plus two App Store profiles (`WAQAR App Store`, `WAQAR Widgets App Store`) are imported
  into a temporary keychain on the runner, from `main` only, through `workflow_dispatch` in the `testflight`
  environment, and always cleaned up.
- The CSR and `.p12` can be made on Windows with OpenSSL 3, using legacy PBE flags for macOS compatibility. Those
  commands were dry-run with a throwaway self-signed key.
- Details and the rejected options: [APPLE_SIGNING_AND_SECRETS.md](../APPLE_SIGNING_AND_SECRETS.md).

**Metadata check, 2026-10-27** (`check_release_config.py --github`; names only, values never read):

| Name | Kind | Status |
|---|---|---|
| `ASC_KEY_ID`, `ASC_ISSUER_ID` | repository secrets | ✅ exist |
| `ASC_PRIVATE_KEY` | repository secret | ⏳ not added |
| `APPLE_DISTRIBUTION_P12_BASE64`, `APPLE_DISTRIBUTION_P12_PASSWORD`, `APP_PROVISIONING_PROFILE_BASE64`, `WIDGET_PROVISIONING_PROFILE_BASE64` | `testflight` environment secrets (recommended) | ⏳ not added |
| `APPLE_TEAM_ID` | variable | ✅ = `N2KXQ7MVY3` |
| `APP_BUNDLE_ID` | variable | ✅ = `com.saudux.waqar` |
| `WAQAR_WIDGET_BUNDLE_ID`, `WAQAR_APP_GROUP_ID` | optional variables | not set (add after registering) |
| Credential-like names in Variables | — | ✅ none |

No secret was created, overwritten or deleted.

## F. App Privacy and export compliance

Full analysis: [APP_PRIVACY_ASSESSMENT.md](../content/APP_PRIVACY_ASSESSMENT.md).

**App Privacy (draft): "Data Not Collected".**
- Processing is on the device and WAQAR has no server.
- Caveat for the owner: `CLGeocoder` sends coordinates to Apple's geocoder. The conservative alternative is "Coarse
  Location, App Functionality, not linked, not tracking".
- Re-assess before network audio or any SDK is added.

**Export compliance:** only Apple OS-provided TLS; no custom or third-party crypto.
- The **exempt** answer is recommended.
- `ITSAppUsesNonExemptEncryption` is **not** added. It is a legal statement and needs the owner's decision (X9).

## G. Location and background capability review

- **Requests:** While Using first; Always only after the user chooses travel updates.
- **Fixes:** one-shot fixes at city accuracy.
- **Background:** significant-change monitoring only with Always plus automatic mode. **No `UIBackgroundModes`** and no
  continuous GPS, so no background capability is needed or added.
- **Capabilities:** App Groups is the only one. The approved Arabic permission text and the Phase 06 location engine
  are unchanged.

## H. Files

| File | Change |
|---|---|
| `progressive/phase-08/WaqarXcodeStarter/App/PrivacyInfo.xcprivacy` | new |
| `progressive/phase-08/WaqarXcodeStarter/Widgets/PrivacyInfo.xcprivacy` | new |
| `progressive/phase-08/WaqarXcodeStarter/project.yml` | manifests as resources (+9 lines) |
| `scripts/ci_generate_project.sh` | requires and lints both manifests |
| `.github/workflows/ios-ci.yml` | static job runs the release-config check; macOS job checks manifests in the Release bundles |
| `scripts/check_release_config.py` | new: non-secret release-config check (`--github`: names only) |
| `scripts/inspect_provisioning_profile.py` | new: offline App Store profile check |
| `docs/APPLE_SIGNING_AND_SECRETS.md`, `docs/TESTFLIGHT_SETUP_WINDOWS_AR.md`, `docs/content/APP_PRIVACY_ASSESSMENT.md` | new |
| `README.md`, `docs/PHASE_STATUS.md`, `docs/KNOWN_ISSUES.md` (X5, X8, X9, X19, F24, W7), `docs/RELEASE_GATE_MATRIX.md` | updated |

No Swift source changed in Phase 08.

## I. Local validation (Windows)

| Check | Result |
|---|---|
| `scripts/check_repo_hygiene.py` (protected files on disk and in the index, notification copy, secrets, identifiers) | ✅ 15/15 |
| `scripts/check_release_config.py` | ✅ 33/33 |
| `scripts/check_release_config.py --github` | ✅ 40/40 on a clean run. Some runs failed on intermittent local TLS certificate errors; the script reports those as "could not read", never as a result |
| Source scan negative check (the file-timestamp use in `OfflineLibrary` is detected) | ✅ |
| `inspect_provisioning_profile.py` on synthetic good and bad profiles | ✅ passes the good one; flags wrong ID, push entitlement, debugging and device list on the bad one |
| OpenSSL 3.5 CSR + legacy `.p12` commands (throwaway key, deleted) | ✅ CSR verifies; `.p12` uses SHA1-3DES + SHA1 MAC |
| Manifests and entitlements parse as property lists (`plistlib`) | ✅ |
| `py_compile` on new scripts; `bash -n ci_generate_project.sh`; `git diff --check` | ✅ |
| Phase 08 static validator | ✅ except its `swiftc` parse step: **NOT RUN** (no Swift toolchain on Windows) |
| Xcode generation, builds, package/simulator tests, manifests inside the bundles | **NOT RUN**: macOS CI pending (Actions quota exhausted) |

## J. Preserved

- **Content:**
  - the 38 protected files, verified;
  - the Quran DB and font;
  - the notification copy (verbatim);
  - the city DB;
  - the adhkar and audio gates.
- **Product and code:**
  - Phase 06/07 code, the ten widgets, the five tabs, the C Light icon and palette;
  - no login, no ads, RTL.
- **Configuration:** approved identifiers, entitlements and Info.plists, including the Arabic permission text.
- **Not done, as instructed:**
  - no billing change, no paid CI, no PR, no merge;
  - no new identifiers or capabilities, no Push Notifications;
  - no certificates or CSRs created for the owner;
  - nothing committed that is a credential.

## K. Owner checklist

Do these in order. Each Apple link is an official help page. The Arabic walkthrough with commands:
[TESTFLIGHT_SETUP_WINDOWS_AR.md](../TESTFLIGHT_SETUP_WINDOWS_AR.md).

1. **Private folder.** Create a signing folder outside the repository and outside Dropbox (e.g.
   `C:\Users\ASUS\WaqarSigning\`), and have a password manager ready.
2. **Membership and Team ID.** Confirm the membership is active and the Team ID is `N2KXQ7MVY3`.
3. **App ID.** Confirm `com.saudux.waqar` exists in the
   [identifiers list](https://developer.apple.com/account/resources/identifiers/list). Do not recreate it.
4. **Widget App ID.** Register the explicit App ID `com.saudux.waqar.widgets`:
   [Register an App ID](https://developer.apple.com/help/account/identifiers/register-an-app-id/).
5. **App Group.** Register `group.com.saudux.waqar`:
   [Register an app group](https://developer.apple.com/help/account/identifiers/register-an-app-group/).
6. **Capabilities.** Enable **App Groups** on both App IDs and assign that group. Enable nothing else (no Push
   Notifications): [Enable app capabilities](https://developer.apple.com/help/account/identifiers/enable-app-capabilities/).
7. **`ASC_PRIVATE_KEY`.** Add the full `.p8` text as the repository secret `ASC_PRIVATE_KEY`, copied to the clipboard,
   never into chat: [Creating API keys](https://developer.apple.com/documentation/appstoreconnectapi/creating-api-keys-for-app-store-connect-api).
   If the `.p8` is lost, stop and tell me. A replacement key and revoking the old one both need your decision.
8. **CSR and certificate.** Create the CSR, either with OpenSSL in Git Bash (signing guide, section 6) or with Keychain
   Access on a Mac ([Create a certificate signing request](https://developer.apple.com/help/account/certificates/create-a-certificate-signing-request/)).
   Then create an **Apple Distribution** certificate from it
   ([Create a certificate](https://developer.apple.com/help/account/certificates/create-a-certificate),
   [Certificate types](https://developer.apple.com/help/account/certificates/certificate-types/)).
   Ask before revoking any existing certificate.
9. **`.p12`.** Build it with the legacy-compatible flags and a long random password. Back it up, then delete the loose
   `.key` and `.pem` copies.
10. **Profiles.** Create two **App Store** profiles, after step 6: `WAQAR App Store` (`com.saudux.waqar`) and
    `WAQAR Widgets App Store` (`com.saudux.waqar.widgets`)
    ([Create an App Store provisioning profile](https://developer.apple.com/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/)).
    Check each with `scripts/inspect_provisioning_profile.py`; the result must be `RESULT: OK` with the same certificate
    SHA-1 as the `.p12`.
11. **Signing secrets.** Add the four signing secrets to **Settings → Environments → testflight** with the exact names
    from section E. Optionally add the variables `WAQAR_WIDGET_BUNDLE_ID` and `WAQAR_APP_GROUP_ID`.
12. **Report back.** Run `python -X utf8 scripts/check_release_config.py --github` and send me the PASS/PENDING/FAIL
    lines (no values). Also tell me:
    - whether steps 4–6 are done;
    - your export-compliance decision ([Apple guidance](https://developer.apple.com/help/app-store-connect/reference/app-information/export-compliance-documentation-for-encryption));
    - your App Privacy choice (section F).

    Confirm that «وقار» exists in [App Store Connect](https://appstoreconnect.apple.com/apps). Do not create testers or
    upload anything yet.

## L. Phase 09 readiness

**BLOCKED.** Phase 09 (signed archive and IPA) needs all of the following:
1. Owner checklist steps 4–11 done and verified (names present, profiles inspected).
2. The GitHub Actions free quota reset (about 2026-11-01). No paid usage.
3. Green macOS CI for PR #6 (Phase 06), then for Phases 07 and 08, merged into `main` one PR at a time with owner
   approval. The signed workflow runs from `main` only.
4. The owner's go-ahead to start Phase 09.

Until then, signing remains **PREPARATION COMPLETE — OWNER ACTION PENDING**, not PASS.

## M. Owner update, 2026-10-27

The owner reported the following after checking the Apple Developer account and GitHub directly. **These are
owner-reported. Claude did not verify them independently**: it has no Apple account access, and GitHub returned HTTP 403
to the names-only check from the Claude session (`check_release_config.py --github`, secrets, variables and environment
policy unreadable). On the status ladder they are **OWNER REPORTED DONE**, not VERIFIED.

| Checklist step (section K) | Owner report |
|---|---|
| 3. App ID `com.saudux.waqar` | exists |
| 4. Widget App ID `com.saudux.waqar.widgets` | registered |
| 5. App Group `group.com.saudux.waqar` | registered |
| 6. App Groups capability | enabled on both App IDs and linked to the group |
| 7. `ASC_PRIVATE_KEY` | the existing `.p8` added as a repository secret (value never shared) |
| 8. Certificate | two Apple Distribution certificates already exist, expiring in 2027. Their private keys are **not recovered yet** |
| 9. `.p12` | **not done**; to be prepared on the owner's Windows PC |
| 10. Profiles | **not created** |
| 11. Signing secrets | **not added** |
| 12. Names check and decisions | pending (names check, export compliance X9, App Privacy choice) |

**Plan for the certificate:** reuse one of the existing certificates if its private key can be recovered
([APPLE_SIGNING_AND_SECRETS.md section 6a](../APPLE_SIGNING_AND_SECRETS.md#6a-reuse-an-existing-certificate-preferred)).
Only if neither key is found, create a new key and certificate (section 6). No existing certificate is revoked without
the owner's decision.

**Not done in this update:** no code, workflow, identifier, certificate, secret or setting changed; no CI run, PR or
merge; Phase 09 not started. Docs only.

## N. Signing assets completed, 2026-10-27

The owner ran every step on the Windows PC. Claude guided the steps and read the outputs from the owner's screenshots.
No private key, password or secret value was shared, shown or committed.

| Item | Result | Evidence |
|---|---|---|
| Certificate | Existing Apple Distribution certificate reused: `Apple Distribution: Saud Alhmad (N2KXQ7MVY3)`, expires 2027-10-04, SHA-1 `D2:50:2B:43:73:19:49:B2:68:B2:3D:06:BC:45:35:76:C3:CB:DE:1B` | `openssl x509` output |
| Private key | Found locally (kept from an earlier project of the owner); its public-key SHA-256 equals the certificate's | `openssl pkey` / `x509 -pubkey` hashes identical |
| `.p12` | Built in a private folder outside the repository and Dropbox with the section 6a flags: MAC `sha1`, `pbeWithSHA1And3-KeyTripleDES-CBC`; same SHA-1 as the certificate. Random password generated by OpenSSL, stored in the owner's password manager; the temporary password file was deleted | `openssl pkcs12 -info` and fingerprint output |
| Profile `WAQAR App Store` | App ID `com.saudux.waqar`, App Group `group.com.saudux.waqar`, no push, no debugging, no devices, expires 2027-10-04, trusts SHA-1 `D2:50:…:DE:1B` | `inspect_provisioning_profile.py app` → `RESULT: OK` |
| Profile `WAQAR Widgets App Store` | App ID `com.saudux.waqar.widgets`, App Group `group.com.saudux.waqar`, no push, no debugging, no devices, expires 2027-10-04, trusts SHA-1 `D2:50:…:DE:1B` | `inspect_provisioning_profile.py widget` → `RESULT: OK` |
| `testflight` environment secrets | `APPLE_DISTRIBUTION_P12_BASE64`, `APPLE_DISTRIBUTION_P12_PASSWORD`, `APP_PROVISIONING_PROFILE_BASE64`, `WIDGET_PROVISIONING_PROFILE_BASE64` | owner screenshot, names only |
| Repository secrets | `ASC_ISSUER_ID`, `ASC_KEY_ID`, `ASC_PRIVATE_KEY` | owner screenshot, names only |

**What the profiles also prove:** both App IDs exist on team `N2KXQ7MVY3` with the App Groups capability and the group
`group.com.saudux.waqar`, and neither has Push Notifications. The section M registrations are therefore verified at
the metadata level, not only owner-reported.

**Owner decisions, 2026-10-27:**
- **Export compliance (X9):** approved. WAQAR uses no non-exempt encryption. `ITSAppUsesNonExemptEncryption = NO` will
  be added to `App/Info.plist` with the Phase 09 signing changes; it is **not** added in Phase 08.
- **App Privacy:** **Data Not Collected** (option A in
  [APP_PRIVACY_ASSESSMENT.md](../content/APP_PRIVACY_ASSESSMENT.md#2-app-privacy-answer-owner-decision-data-not-collected)).
  Entered by the owner in App Store Connect before external testing.

**Notes:**
- The Apple portal reported two profiles named `WAQAR Widgets App Store` while the second was being created. The two
  downloaded copies were byte-identical (same SHA-256), so the stored secret is unaffected. A duplicate entry in the
  portal is harmless; removing it needs the owner's decision.
- The scripted names check (`check_release_config.py --github`) has still not run. It needs a token that can read
  secret metadata, on the owner's PC.

**Status:** signing is **VERIFIED (metadata)**. Phase 08 stays **not PASS** until a Phase 09 signed archive in GitHub
Actions proves the certificate, both profiles and the entitlements together, and the Phase 06–08 macOS CI is green.
Phase 09 was not started.

**Update 2026-10-29:** the macOS CI is green and Phases 06–08 are merged (PR #6, `3b354c4`, run 40853261574): the
privacy manifests are inside both Release bundles. Phase 08 is **ENGINEERING PASS**; signing PASS still needs the
Phase 09 signed archive.
