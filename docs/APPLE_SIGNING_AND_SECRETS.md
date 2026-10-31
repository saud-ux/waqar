# WAQAR — Apple signing and GitHub secrets (Phase 08)

How WAQAR will be signed for TestFlight without a Mac and without exposing a credential.
Phase 08 only **prepares** this. Nothing here signs, archives or uploads (that is Phase 09 and 10).
The Arabic owner walkthrough is [TESTFLIGHT_SETUP_WINDOWS_AR.md](TESTFLIGHT_SETUP_WINDOWS_AR.md).

## 1. Rules

- Never paste a private key, `.p8` contents, `.p12` password, Apple ID password or verification code into chat, an issue,
  a commit or a file inside the repository.
- Keep signing files in a private folder **outside the repository and outside Dropbox**, for example
  `C:\Users\<you>\WaqarSigning\`. The repository itself lives inside Dropbox, so anything placed next to it is synced.
- `.gitignore` already blocks `*.p8 *.p12 *.cer *.certSigningRequest *.mobileprovision *.key *.pem *.keychain-db`.
  `scripts/check_repo_hygiene.py` and `scripts/check_release_config.py` fail if one is tracked or appears in history.
- Checks read secret **names** only. GitHub never returns secret values through its API, and no WAQAR script asks for them.
- Do not overwrite or delete an existing secret, revoke a key or a certificate, or recreate the App Store Connect app
  without a separate owner decision.

## 2. Status ladder

| State | Meaning |
|---|---|
| NOT STARTED | Nothing done yet. |
| PREPARATION COMPLETE — OWNER ACTION PENDING | Repository configuration and instructions ready; Apple or GitHub steps wait for the owner. |
| OWNER REPORTED DONE | The owner says a step is done; not yet checked. |
| VERIFIED (metadata) | Checked without secrets: secret names exist (`check_release_config.py --github`), a profile passes `inspect_provisioning_profile.py`. |
| PASS | A signed Phase 09 archive in GitHub Actions proves the certificate, both profiles and the entitlements work together. |

Only a signed archive moves signing to PASS. A secret that exists may still hold the wrong file.

## 3. Identifiers (approved, do not rename)

| Item | Value | Where it is configured |
|---|---|---|
| Team ID | `N2KXQ7MVY3` | variable `APPLE_TEAM_ID`; `project.yml` reads it through `WAQAR_DEVELOPMENT_TEAM` |
| App bundle ID | `com.saudux.waqar` | variable `APP_BUNDLE_ID`; `project.yml`; registered by the owner |
| Widget bundle ID | `com.saudux.waqar.widgets` | `project.yml`; registered by the owner (**owner reported done**, 2026-10-27) |
| App Group | `group.com.saudux.waqar` | both `.entitlements` files; `WaqarWidgetStorage.appGroup`; registered and enabled on both App IDs (**owner reported done**, 2026-10-27) |
| App Store Connect app | وقار · iOS · Arabic · SKU `WAQAR-IOS-001` | exists; do not recreate |
| API key | `Waqar-TestFlight`, role App Manager | secrets `ASC_KEY_ID`, `ASC_ISSUER_ID` exist; `ASC_PRIVATE_KEY` added by the owner (**owner reported done**, 2026-10-27; name not yet re-checked) |

Capabilities: **App Groups only**, on both App IDs. No Push Notifications (WAQAR uses local notifications only),
no background modes, no other capability.

## 4. Signing method (decision)

**Manual signing with an Apple Distribution `.p12` and two App Store provisioning profiles, imported into a temporary
keychain on the macOS runner.**

Why:
- It needs no Mac: the CSR and `.p12` can be made with OpenSSL on Windows (Git Bash includes OpenSSL 3).
- Everything is explicit. The runner never creates or changes Apple certificates or profiles, so a misconfigured
  workflow cannot touch the Apple account.
- The API key is App Manager. Phase 10 uses it to upload builds. Phase 09 does not rely on it for automatic or
  cloud-managed signing, which would create signing assets from CI.

Rejected:
- **Automatic signing in CI** (`-allowProvisioningUpdates` with the API key): the runner would create or change
  certificates and profiles on the account, and it depends on the key's role.
- **fastlane match**: needs another private repository or bucket, plus its own passphrase.

Phase 09 implements this in `.github/workflows/testflight.yml` (manual dispatch, `main` only):
1. **Linux `verify` job:** hygiene and release-config checks, then `scripts/verify_ci_passed.py` proves that the commit
   passed iOS CI (its PR run, or a manual run on that commit, with only docs changed since). No secret is used.
2. **macOS `archive` job in the `testflight` environment:** a temporary keychain with a random password; Apple's WWDR
   G3/G6 intermediates; the `.p12` imported and its decoded file deleted at once; the key partition list set.
3. `scripts/ci_signing.py profiles`: both profiles must pass `inspect_provisioning_profile.py` and trust the one
   identity in the keychain; they are installed by UUID; a generated `signing.xcconfig` signs each target manually
   (`PROVISIONING_PROFILE_SPECIFIER` picked per bundle ID) and sets the build number; `ExportOptions.plist` maps both
   bundle IDs to their profile UUIDs (`app-store-connect`, manual).
4. `xcodebuild archive` with `-xcconfig`, then `-exportArchive`.
5. `scripts/ci_signing.py verify-ipa`: `codesign --verify --strict --deep`, Apple Distribution authority and team,
   entitlements (App Group, `get-task-allow` false, `beta-reports-active`, no push), embedded profile UUIDs, versions,
   `ITSAppUsesNonExemptEncryption`, portrait only, icon, privacy manifests, all for the app and the widget.
6. The `.ipa` is kept as a private artifact for 3 days; a final `if: always()` step deletes the keychain, the installed
   profiles and every decoded file.

**Build number:** `<workflow run number>.<attempt>` (for example `3.1`, then `3.2` on a rerun). It is unique and
increasing for every attempt, so a rerun never reuses a number.

`project.yml` keeps `CODE_SIGN_STYLE: Automatic`; only the signed archive overrides it through the generated
`xcconfig`, so unsigned simulator CI is unaffected.

## 5. Secrets and variables

Use these exact names (no renames, no duplicates):

| Name | Kind | Where | Content | Status (2026-10-27, names only) |
|---|---|---|---|---|
| `ASC_ISSUER_ID` | Secret | Repository | API issuer ID | ✅ exists |
| `ASC_KEY_ID` | Secret | Repository | `Waqar-TestFlight` key ID | ✅ exists |
| `ASC_PRIVATE_KEY` | Secret | Repository | full text of the `.p8`, including the BEGIN/END lines | ✅ name present (2026-10-27, owner screenshot) |
| `APPLE_DISTRIBUTION_P12_BASE64` | Secret | `testflight` environment (recommended) | base64 of the `.p12` | ✅ name present (2026-10-27) |
| `APPLE_DISTRIBUTION_P12_PASSWORD` | Secret | `testflight` environment | the `.p12` export password | ✅ name present (2026-10-27) |
| `APP_PROVISIONING_PROFILE_BASE64` | Secret | `testflight` environment | base64 of the app's App Store profile | ✅ name present (2026-10-27) |
| `WIDGET_PROVISIONING_PROFILE_BASE64` | Secret | `testflight` environment | base64 of the widget's App Store profile | ✅ name present (2026-10-27) |
| `APPLE_TEAM_ID` | Variable | Repository | `N2KXQ7MVY3` | ✅ matches |
| `APP_BUNDLE_ID` | Variable | Repository | `com.saudux.waqar` | ✅ matches |
| `WAQAR_WIDGET_BUNDLE_ID` | Variable (optional) | Repository | `com.saudux.waqar.widgets` | not set (add after registering) |
| `WAQAR_APP_GROUP_ID` | Variable (optional) | Repository | `group.com.saudux.waqar` | not set (add after registering) |

**Where secrets go:**
- **Signing secrets** go in the `testflight` environment. Its secrets are released only to jobs that target it, and the
  environment accepts deployments from `main` only.
- **`ASC_PRIVATE_KEY`** stays a repository secret, next to the two existing `ASC_*` secrets, as the master plan
  specifies. The Phase 09/10 workflow reads either location, so nothing needs moving.
- **Never use Variables** for keys, passwords or profiles: Variables are readable in plain text. The checker fails if a
  credential-like name appears there.
- **Free-plan limit:** required reviewers on environments are not available for this private repository. The
  protection is the `main`-only branch policy plus `workflow_dispatch`. Branch protection on `main` is not available
  on this plan either (KNOWN_ISSUES S3), so keep write access to the owner alone.

Check names at any time (reads metadata only, prints no value):

```bash
python -X utf8 scripts/check_release_config.py --github
```

## 6. Distribution certificate on Windows (owner)

**Owner report, 2026-10-27:** the account already has two Apple Distribution certificates (expiring 2027). Their
private keys have not been found yet. Try [section 6a](#6a-reuse-an-existing-certificate-preferred) first, which changes
nothing at Apple. Use this section (a new key and certificate) only if neither key can be recovered.

Apple documents creating the CSR with Keychain Access on a Mac
([Create a certificate signing request](https://developer.apple.com/help/account/certificates/create-a-certificate-signing-request/)).
Without a Mac, OpenSSL produces an equivalent CSR. This route is **not** described by Apple, but it is widely used.
The owner chooses which to use; the output is the same kind of file.

The commands below were dry-run on 2026-10-27 with OpenSSL 3.5 in Git Bash, using a throwaway self-signed key. Run them
in **Git Bash**, inside your private folder:

```bash
mkdir -p ~/WaqarSigning && cd ~/WaqarSigning
openssl genrsa -out waqar_distribution.key 2048
MSYS_NO_PATHCONV=1 openssl req -new -key waqar_distribution.key -out waqar_distribution.certSigningRequest -subj "/emailAddress=YOUR_APPLE_ACCOUNT_EMAIL/CN=WAQAR Distribution/C=SA"
```

- `MSYS_NO_PATHCONV=1` stops Git Bash from turning `/emailAddress=…` into a Windows path.
- `waqar_distribution.key` is the **private key**. Never upload it, sync it or share it.

**At Apple:**
1. Create an **Apple Distribution** certificate from the CSR
   ([Create a certificate](https://developer.apple.com/help/account/certificates/create-a-certificate),
   [Certificate types](https://developer.apple.com/help/account/certificates/certificate-types/)).
2. Download the `.cer` into the same folder (the steps below call it `distribution.cer`).
3. An account can hold only a limited number of distribution certificates. If the limit is reached, **ask before
   revoking** one: revoking can break other apps or team members
   ([Revoke certificates](https://developer.apple.com/help/account/certificates/revoke-certificates/)).

**Build the `.p12`.** OpenSSL 3 encrypts `.p12` files with AES/PBKDF2 by default, and macOS `security import` on the
runner may reject that. Use the older algorithms explicitly:

```bash
openssl x509 -inform DER -in distribution.cer -out distribution.pem
openssl pkcs12 -export -inkey waqar_distribution.key -in distribution.pem -out waqar_distribution.p12 -name "WAQAR Apple Distribution" -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1
```

OpenSSL prompts for an export password, which becomes `APPLE_DISTRIBUTION_P12_PASSWORD`. Use a long random password
and keep it in a password manager.

**Check it locally** (prompts for the password and prints only the subject, expiry and fingerprint):

```bash
openssl pkcs12 -in waqar_distribution.p12 -nokeys -clcerts | openssl x509 -noout -subject -enddate -fingerprint -sha1
```

**Back up** `waqar_distribution.p12`, its password and the `.key` in a password manager or encrypted storage. Then delete
the loose `.key` and `.pem` copies from the folder.

## 6a. Reuse an existing certificate (preferred)

A certificate downloaded from Apple (`.cer`) holds only the public part. It is usable only together with the private key
created with its CSR. Nothing below changes the Apple account. Downloading a `.cer` is read-only.

1. **Find candidates on Windows** (prints file names and certificate details only, never key material):

   ```powershell
   Get-ChildItem -Path $HOME -Recurse -Force -ErrorAction SilentlyContinue -Include *.p12,*.pfx,*.key,*.pem,*.certSigningRequest |
     Select-Object FullName, LastWriteTime
   Get-ChildItem Cert:\CurrentUser\My | Where-Object Subject -like '*Apple Distribution*' |
     Select-Object Subject, NotAfter, Thumbprint, HasPrivateKey
   ```

   Also check the password manager, encrypted backups and any Mac used earlier (Keychain Access → My Certificates, a
   certificate with a key under it). If the portal shows a certificate as created or managed by Xcode, its key may be held
   by Xcode or Apple and not be exportable: treat it as not recoverable.
2. **Download each existing Apple Distribution `.cer`** from the certificates list into the private folder and print
   its fingerprint:

   ```bash
   openssl x509 -inform DER -in distribution.cer -noout -subject -enddate -fingerprint -sha1
   ```

   A Windows store `Thumbprint` is the same SHA-1 without colons.
3. **Prove the match** before using anything. The two hashes must be identical:

   ```bash
   openssl x509 -inform DER -in distribution.cer -noout -pubkey | openssl sha256
   openssl pkey -in candidate.key -pubout | openssl sha256
   ```

   For a `.p12`/`.pfx` candidate, its certificate SHA-1 must equal the Apple one (prompts for its password):

   ```bash
   openssl pkcs12 -in candidate.pfx -nokeys -clcerts | openssl x509 -noout -fingerprint -sha1
   ```

   If OpenSSL reports an unsupported algorithm for an old file, add `-legacy` to that `pkcs12` command.
4. **Windows store only:** export the certificate from `certmgr.msc` → Personal → Certificates with **Yes, export the
   private key**, format `.pfx`, encryption **TripleDES-SHA1**, a long password, into the private folder.
5. **Re-pack into the WAQAR `.p12`** with the legacy-compatible flags (skip only if the file already reports
   `pbeWithSHA1And3-KeyTripleDES-CBC` and a `sha1` MAC in `openssl pkcs12 -info -noout`). The extracted key stays
   encrypted with a temporary passphrase:

   ```bash
   openssl pkcs12 -in candidate.pfx -nocerts -out waqar_distribution.key
   openssl pkcs12 -in candidate.pfx -nokeys -clcerts -out distribution.pem
   openssl pkcs12 -export -inkey waqar_distribution.key -in distribution.pem -out waqar_distribution.p12 -name "WAQAR Apple Distribution" -keypbe PBE-SHA1-3DES -certpbe PBE-SHA1-3DES -macalg sha1
   ```

   With a matching loose `.key` instead of a `.pfx`, run only the section 6 `x509` and `pkcs12 -export` commands.
6. Run the section 6 **Check it locally** command, back up the `.p12` and its password, then delete the loose `.key` and
   `.pem` copies. Note which certificate (SHA-1) was used: both profiles must be created with that one.

Commands in steps 3 and 5 were dry-run on 2026-10-27 (OpenSSL 3.0) with a throwaway self-signed key: the matching key
gave the same public-key hash, a different key did not, and the re-packed `.p12` used SHA1-3DES with a SHA1 MAC.

If no key matches either certificate, use section 6. Do not revoke an existing certificate without the owner's
decision.

## 7. App IDs, App Group and profiles (owner)

**Owner report, 2026-10-27:** steps 1–3 are done (widget App ID, App Group, App Groups enabled and linked on both App
IDs). This is owner-reported and not independently verified. Steps 4–5 (profiles) are not started; do them after the
certificate is settled (section 6a or 6).

1. Register the widget App ID `com.saudux.waqar.widgets` (explicit, not wildcard)
   ([Register an App ID](https://developer.apple.com/help/account/identifiers/register-an-app-id/)).
2. Register the App Group `group.com.saudux.waqar`
   ([Register an app group](https://developer.apple.com/help/account/identifiers/register-an-app-group/)).
3. Enable the App Groups capability on **both** App IDs and assign that group to each
   ([Enable app capabilities](https://developer.apple.com/help/account/identifiers/enable-app-capabilities/)).
   Do not enable Push Notifications.
4. Create two **App Store** distribution profiles with the Apple Distribution certificate
   ([Create an App Store provisioning profile](https://developer.apple.com/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/)):
   - `WAQAR App Store` for `com.saudux.waqar`
   - `WAQAR Widgets App Store` for `com.saudux.waqar.widgets`

   Create them **after** step 3: a profile records the capabilities that exist when it is generated. If capabilities
   change later, regenerate and download it again
   ([Edit, download, or delete profiles](https://developer.apple.com/help/account/provisioning-profiles/edit-download-or-delete-profiles/)).
5. Check each downloaded profile offline:

   ```bash
   python -X utf8 scripts/inspect_provisioning_profile.py app    ~/WaqarSigning/WAQAR_App_Store.mobileprovision
   python -X utf8 scripts/inspect_provisioning_profile.py widget ~/WaqarSigning/WAQAR_Widgets_App_Store.mobileprovision
   ```

   Its certificate SHA-1 must match the one printed for the `.p12` in section 6.

## 8. Putting files into GitHub secrets (owner, Windows PowerShell)

Copy a file's base64 to the clipboard without showing it, paste it into the secret field on GitHub, then clear the
clipboard:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\WaqarSigning\waqar_distribution.p12")) | Set-Clipboard
```

Repeat for the two `.mobileprovision` files. For `ASC_PRIVATE_KEY`, copy the `.p8` text itself (not base64):

```powershell
Get-Content -Raw "$HOME\WaqarSigning\AuthKey_XXXXXXXXXX.p8" | Set-Clipboard
```

After each paste:

```powershell
Set-Clipboard -Value " "
```

Secrets are added under the repository's **Settings → Secrets and variables → Actions** (repository secrets), or under
**Settings → Environments → testflight** (environment secrets).

## 9. The `.p8` key

- Apple lets you download an API key's `.p8` **only once**
  ([Creating API keys for App Store Connect API](https://developer.apple.com/documentation/appstoreconnectapi/creating-api-keys-for-app-store-connect-api)).
- If it was downloaded and kept, put its text into `ASC_PRIVATE_KEY` and keep the backup offline.
- **If it is lost:**
  - The key cannot be downloaded again. Do not create another key or revoke `Waqar-TestFlight` without an owner
    decision.
  - The fix is to create a new key, then replace `ASC_KEY_ID` and add its `ASC_PRIVATE_KEY`. That overwrites an
    existing secret, so it needs approval.
  - Revoke the old key only after the new one works, and only with the owner's authorization.
- The `.p8` is never committed. `AuthKey_*.p8` is ignored, and the hygiene scan fails on any private-key header.

## 10. What Phase 08 verified, and what it did not

**Verified:**
- the identifiers in `project.yml`, both entitlements files, the storage code and the Info.plists;
- both privacy manifests;
- no credential files in the tree or in Git history;
- the workflows contain no signing or upload step;
- GitHub secret and variable **names**, the variable values against the approved IDs, and the `testflight` branch
  policy.

**Not verified (cannot be, without the owner and Apple):**
- that the widget App ID and the App Group are registered;
- that a distribution certificate exists;
- that the profiles are valid;
- that `ASC_PRIVATE_KEY` holds the right key.

**Owner-reported, 2026-10-27 (not independently verified):** widget App ID and App Group registered, App Groups
enabled on both App IDs, two Apple Distribution certificates exist (2027), `ASC_PRIVATE_KEY` added. Still open: the
private key / `.p12`, both profiles, the four `testflight` secrets, and a names check.

**Update, 2026-10-27: VERIFIED (metadata).** The existing certificate expiring 2027-10-04 (SHA-1
`D2:50:2B:43:73:19:49:B2:68:B2:3D:06:BC:45:35:76:C3:CB:DE:1B`) was reused through section 6a: its key matched, the `.p12` was built with the
legacy flags, both App Store profiles pass `inspect_provisioning_profile.py` and trust that certificate, and all seven
secret names are present. Details: [PHASE_08_REPORT.md section N](phases/PHASE_08_REPORT.md#n-signing-assets-completed-2026-10-27).

Signing stays **PREPARATION COMPLETE — OWNER ACTION PENDING** until the owner's steps are done, then VERIFIED
(metadata), then PASS after the Phase 09 signed archive.
