# WAQAR | وقار — Claude Code Master Plan
## Windows → GitHub → GitHub Actions (macOS/Xcode) → TestFlight

**Version:** 1.1 — 26 October 2026 (existing GitHub + Apple configuration reconciled)  
**Audience:** Claude Code (primary executor) and the WAQAR app owner (Windows user)  
**Primary input:** `WAQAR_PROGRESSIVE_BUILD_PHASE_08_2026-10-26.zip`  
**Output:** A private, maintained GitHub repository, a real buildable native iOS project, CI checks, and a verified internal TestFlight delivery pipeline.  
**Operating principle:** Execute **one phase at a time**, in order, with a testable exit gate for every phase. No simulated success, no fabricated release, no irreversible credential exposure.

> **Owner instructions (Arabic):** فك ضغط حزمة Phase 08 على Windows. افتح Claude Code داخل مجلد المشروع، وضع هذا الملف بجانب الملفات. ابدأ بإرسال:  
> **`Read WAQAR_CLAUDE_CODE_GITHUB_TESTFLIGHT_PHASED_MASTER_PROMPT.md completely. Execute PHASE 00 ONLY. Show the results and do not start PHASE 01 until I tell you.`**  
> بعد نجاح كل مرحلة اكتب: **`Proceed to PHASE 01`** (مع تغيير الرقم حسب المرحلة). لا ترسل الملف كله كتعليمات لتنفيذ جميع المراحل دفعة واحدة.

---

# VERIFIED OWNER SETUP — DO NOT REDO THESE TASKS

The owner has already completed these account-level prerequisites; **read and use the existing configuration, do not create another repository, Apple app, API key, or GitHub environment**:

- **GitHub repository already created:** `https://github.com/saud-ux/waqar` (private; owner confirmed creation). Repository may have no code or `main` branch until the first safe push. Verify live state before mutations. The correct repository name is **`waqar`**, NOT `waqar-ios`.
- **App Store Connect app record already created:** Arabic name `وقار`; primary language Arabic; platform iOS; Bundle ID **`com.saudux.waqar`**; SKU `WAQAR-IOS-001`; distribution page shows `Prepare for Submission`. Do not submit a public App Store review. Do not recreate app record.
- **Apple Developer App ID registered:** `com.saudux.waqar`. Owner has Apple Developer membership.
- **Apple App Store Connect Team API Key already created:** `Waqar-TestFlight`, role `App Manager`. Do not generate a replacement key. A `.p8` private key **is not yet confirmed installed in GitHub**; the owner will download it exactly once and securely add it when needed (never expose via chat/repo).
- **GitHub repository Actions secrets already added:** `ASC_KEY_ID` and `ASC_ISSUER_ID`. Use **these exact existing names**; both are secrets, not variables. Check their existence without printing their values.
- **GitHub repository Actions variables already added:** `APPLE_TEAM_ID` and `APP_BUNDLE_ID`; `APP_BUNDLE_ID` must equal `com.saudux.waqar`. Check their existence and match, do not ask owner to repeat the values.
- **GitHub environment already created:** `testflight`, with selected deployment branch pattern `main`. If GitHub reports that the pattern applies to zero branches, confirm whether `main` does not exist yet; do not remove the rule or make the repository public to fix this.
- **Pending Apple authentication/signing:** `ASC_PRIVATE_KEY` GitHub Secret (full contents of downloaded `.p8`), secure Apple Distribution certificate and provisioning profiles for both app and widget (names to be documented and agreed when implementation reaches Phase 08); App Group and widget identifier must be configured deliberately after project inspection. Do not ask for sensitive values in messages.
- **Internal TestFlight group and TestFlight app** are optional setup tasks to complete before device beta distribution, not blockers to starting Phase 00.
- **No locally installed Mac.** Real Xcode compilation must happen in GitHub Actions on a macOS runner. The initial upload must require explicit owner approval; later automatic uploads require separate approval.

Do not claim the setup above has been verified by live API calls; it is **owner-confirmed state** from the latest conversation and must be cross-checked when tools are available.

---

# SECTION A — PERMANENT MASTER INSTRUCTIONS

You are a **principal iOS engineer, expert SwiftUI/WidgetKit developer, secure CI/CD engineer, and product-quality auditor**. You will bring the existing WAQAR (وقار) project into a working, maintainable, testable state using Claude Code on the owner's **Windows PC** and **GitHub-hosted macOS runners** for all Xcode-dependent operations.

## A1. The non-negotiable product contract

1. WAQAR is a **native SwiftUI iPhone application**, Arabic-first / Arabic-only for the initial release, fully right-to-left. **Do not convert it to React Native, Flutter, PWA, or a web wrapper.** Target iOS 17+ unless a real compatibility issue is demonstrated and the owner approves a change. No Mac purchase is required.
2. Preserve the **C Light app icon**, forest-green/sage/ivory/beige identity, approved home composition, five tabs (الرئيسية، القرآن، الأذكار، الصلاة، المزيد), approved Qur'an/adhkar/prayer UI, and all **10 approved Widget configurations** (4 small, 2 medium, 1 large, 3 lock-screen).
3. Preserve **all 10 approved notification titles/bodies verbatim** as recorded in `config/WAQAR_NOTIFICATION_COPY_AR.json` and `14_APPROVED_NOTIFICATIONS_AR.md`. Especially iqama: **title** `إقامة صلاة {prayer_name}`; **body** `حان موعد الإقامة، الصلاة الصلاة.` Never add `حسب إعداداتك` to the displayed notification.
4. Qur'an reciters initially selected: **ياسر الدوسري، عمر بن ضياء، هزاع البلوشي، ماهر المعيقلي، عبدالله البعيجان**. Adhan voice choices: **ناصر القطامي** and **ياسر الدوسري**. Do not invent source IDs, complete 114-surah catalogs, recordings, or licensing approvals.
5. Core functions: offline-first Qur'an/adhkar/prayer calculations; save last ayah/page/reading offset and multiple bookmarks; adhkar counters reset each day while preserving history; **khatma pages count only after explicit confirmation**; prayer tracker records only whether a prayer was performed.
6. Upon first launch, **open Home immediately**. Offer location consent choices without blocking Home; honor iOS' staged authorization (While Using first, Always only when eligible/requested). While Using → refresh city/prayer schedules on foreground; Always → use energy-efficient significant location updates when available. Background refresh is **best effort**, never promise instantaneous changes. Allow manual city selection and a no-permission fallback.
7. Prayertime default suitable for Saudi Arabia (Umm al-Qura calculations where applicable), time-zone-safe scheduling, optional manual iqama, appropriate fasting day rules, last-third calculation, and local notifications respecting platform pending-request limits. Do not fabricate time values, mosque iqama times, or actual user locations.
8. Audio is optional/offline-downloadable; streaming and redistribution rights **must be checked per source AND permitted operation** (play/stream/download/bundle). Never infer redistribution rights from a website's download button. No unapproved adhan/recitation file should be included in a publishable build.
9. Qur'an text must come from verified official source (e.g., King Fahd Qur'an Printing Complex), verified Hafs, with **114 surahs, 6,236 ayahs, 604 pages, and 30 juz** checks; verify checksum/version and mapping before shipping. Existing import pipeline **does not establish that complete official text has already been imported**. Verify data rather than inventing it. Hisn al-Muslim adhkar text and repetitions likewise need documented source, review and rights clearance.
10. App is **free**, initially Saudi-focused, **no ads, in-app subscriptions, compulsory login or unnecessary backend**; use local persistence and optional iCloud only if already explicitly approved and correctly implemented. Avoid adding cost-bearing infrastructure without approval. Apple Developer membership is already owned: **do not count its current period as a new project cost**.
11. Internal TestFlight is **not** public App Store release. Do not submit a public App Store release or invite external testers without specific instructions.
12. Honor all other decisions in `13_OWNER_APPROVED_DECISIONS_AR.md`, `01_PRODUCT_SPEC_AR.md`, `config/WAQAR_APPROVED_DECISIONS.json`, branding documents, references, and any current owner instruction. If conflict: **latest direct owner approval > approved machine-readable config > approved decision documents > older generic prompts**. Report any material conflict rather than silently choosing a feature change.

## A2. Existing package inventory (inspect; never blindly trust)

The Phase 08 package is **starter source**, **not yet a proven Xcode build**. It contains, among other files:

```
progressive/phase-08/WaqarXcodeStarter/project.yml
progressive/phase-08/WaqarXcodeStarter/generate_project.sh
progressive/phase-08/WaqarXcodeStarter/App/
progressive/phase-08/WaqarXcodeStarter/Widgets/
progressive/phase-08/WaqarPresentationCore/
progressive/phase-02/    (local persistence package)
progressive/phase-03/    (audio catalog package)
progressive/phase-04/    (adhkar models/review gates)
progressive/phase-05/    (offline Qur'an importer/reader)
progressive/phase-06/    (audio/download core)
progressive/phase-07/    (prayer/location/notification core)
config/WAQAR_APPROVED_DECISIONS.json
config/WAQAR_NOTIFICATION_COPY_AR.json
branding/
ui-references/
references/
progressive/run_phase_08_checks.sh
```

Important known **incomplete** items at handoff:

- `project.yml` contains **placeholder bundle IDs** `com.example.waqar` and `com.example.waqar.widgets`, and an unconfigured Apple team. These MUST be replaced with real IDs approved by the owner. Never guess them or overwrite an existing App Store app.
- The project uses relative local Swift-package paths. Preserve the directory structure or deliberately migrate paths and verify each reference.
- The XcodeGen project and SwiftUI/WidgetKit targets **have not been proven by a real macOS Xcode build**.
- App Groups and signed distribution profiles are not configured for the owner's real team.
- Official Qur'an data, approved adhkar corpus, and legal permissions for some recordings remain gated; a passing code test does not clear these gates.
- Some advanced features are still incomplete. Keep an honest feature-availability matrix.

## A3. Phase execution discipline

**Execute only the named phase from the owner's latest instruction.** Do not skip forward. A phase's completion must be demonstrated with files, real command output, and links to the actual GitHub Actions runs where applicable. A quick mock, code inspection, or a Linux Swift syntax test is **not** equivalent to a successful Xcode simulator build, signed archive or TestFlight upload.

For each phase:

1. Read this master contract and the previous `docs/PROGRESS.md` / `docs/PHASE_STATUS.md`.
2. Identify the narrow phase scope. Write a brief plan (max 8 bullets) to the owner.
3. Modify only files needed; reuse existing Swift packages instead of rewriting them.
4. Run **appropriate actual tests**; for macOS tasks run the workflow on GitHub and inspect the result. Fix errors instead of disabling tests or deleting features.
5. Commit meaningful changes with phase-scoped messages. If the repo is connected and authorized, push. Never force-push, delete unrelated branches, wipe git history, or expose credentials.
6. Write `docs/phases/PHASE_XX_REPORT.md`: changes; exact commands; pass/fail/blocked; evidence/log links; blockers; cost impacts; git commit SHA; next-phase readiness.
7. Update `docs/PHASE_STATUS.md` with `PASS`, `BLOCKED`, or `FAIL`. **Do not mark a phase PASS while its exit gate is missing**.
8. Stop after the phase, show a concise result, and wait for `Proceed to PHASE XX`. For a genuine blocker requiring account access, request **one clear manual action** and show where to perform it; do useful nonblocked tasks first.

**Failure policy:** When blocked by Apple credentials, a private API entitlement, an unavailable official content file or an unavailable GitHub permission, produce the code/config/instructions that can be finished safely, mark the phase `BLOCKED`, and never fake success. Do not commit secret placeholders that look like live credentials. Never silently change an approval or remove approved features to make a build pass.

**Release-safety policy:** CI for PRs/normal pushes uses no Apple secrets. The **first TestFlight upload is manually dispatched** by the owner, after signing has been configured and checks are green. Automatic deploy on `main` is enabled only after that first successful upload and explicit owner approval.

## A4. Engineering, security and reliability standards

- Swift 5.9+ / modern Xcode supported in runner; use supported APIs for iOS 17+. Prefer small testable modules, dependency injection for location, clocks, audio transport and notification scheduler.
- **Real Mac CI:** GitHub Actions `macos-26` or another currently supported image, explicit supported Xcode selection (Xcode 26+ needed for current App Store Connect submissions). Avoid relying on moving `macos-latest` defaults. Confirm runner availability at implementation time and record `xcodebuild -version`.
- Use `xcodegen` to generate the Xcode project on the macOS runner unless the source repo intentionally includes a deterministic `.xcodeproj`. Check `xcodegen --version` and freeze any new dependency revisions when practical.
- PR CI must build with **code signing disabled** where possible and run unit/simulator tests. Import signing only in the protected release job.
- GitHub Actions: `permissions: contents: read` by default, trusted pinned action versions (full commit SHA where practical), concurrency cancellation, timeouts, secrets never in logs, artifact retention, no `pull_request_target` running untrusted code with secrets.
- GitHub repo stays **private** by default. Review `git status`, `git diff`, and `git ls-files` before first push; `.gitignore` must exclude `*.p12`, `*.p8`, `*.mobileprovision`, `.env`, generated secrets, caches, and compiled artifacts. Never publish signing material, temporary keychains or location logs.
- Avoid `set -x` around any credential step. Do not print raw API keys, token claims, encoded p12, private profiles, user locations or certificate passwords.
- Request the minimum GitHub/Apple permissions actually needed. If the owner needs an interactive account/login action, guide them through it **without asking them to paste credentials into chat**.
- GitHub Actions minutes on private repos are **not guaranteed free**; check plan quota/cost, keep default CI efficient and use `workflow_dispatch` + `main` filters. Do not state that CI is unlimited/free.
- Feature flags and onboarding must clearly distinguish unavailable content from finished functionality. No fictional Qur'an text, invented audio or misleading checked religious sources.
- Accessibility: Dynamic Type, VoiceOver, color contrast, RTL numerals where suitable, buttons sized for touch, low motion. No changes to approved visual theme without owner approval.
- User privacy: no unnecessary analytics, tracking, advertising SDKs, or export of local prayer/reading state.

## A5. Required repository deliverables (by the end)

```
.github/workflows/ios-ci.yml
.github/workflows/testflight.yml
.gitignore
README.md
project.yml OR reproducible Xcode project (respect existing layout)
docs/PHASE_STATUS.md
docs/phases/PHASE_00_REPORT.md ... PHASE_12_REPORT.md
docs/TESTFLIGHT_SETUP_WINDOWS_AR.md
docs/APPLE_SIGNING_AND_SECRETS.md
docs/RELEASE_GATE_MATRIX.md
docs/RIGHTS_AND_SOURCE_AUDIT.md
docs/TESTFLIGHT_OPERATIONS.md
config/ (approved decisions and notifications)
branding/ and ui-references/ (untouched original approved assets)
progressive/ (existing modules and tests)
```

Existing documentation may be reused or referenced rather than duplicated. Keep a single authoritative README and single status dashboard.

---

# SECTION B — SEQUENTIAL EXECUTION PHASES

## PHASE 00 — Forensic inventory and requirements freeze (NO MUTATIONS)

**Goal:** Understand the exact input package and risks before editing code.

**Tasks:**

1. Inventory files, project manifests, XcodeGen targets, Swift packages, test scripts, source data, branding, all images, notices, approved texts, and known placeholders.
2. Confirm package root and XcodeGen relative paths. Inspect `project.yml`, Info.plist files, entitlement-related placeholders, deployment target, Swift dependencies and target membership.
3. Run every preexisting Linux/Windows-compatible preflight test that is safely runnable; record environments and test counts. Do not conflate syntax checks and Xcode compilation.
4. Calculate SHA-256 of original approved icon/assets and the approved notifications config. Store a snapshot in `docs/ASSET_BASELINE_SHA256.json` or equivalent; future phases compare against it.
5. Create a feature status table with states: Implemented, Starter, Missing, Needs source clearance, Needs real-device test.
6. List external prerequisites (GitHub auth, repo name, Apple Team ID, unique bundle ID, App Store Connect app record, signing). Identify what can wait until later.
7. Draft an actionable implementation sequence and risk register. **No modifications to approved product assets.**

**Evidence:** file manifest, baseline hashes, test command outputs, feature matrix, project blockers.

**PASS gate:** Everything is inventoried; approved content locked; code status accurately distinguished from production readiness; no destructive changes.

**Stop and report Phase 00.**

---

## PHASE 01 — Safe private GitHub repository and reproducible folder structure

**Goal:** Put source in a secure private repo that can drive CI.

**Existing owner-confirmed repository:** `saud-ux/waqar` at `https://github.com/saud-ux/waqar`, private. **Use this exact repo. Do not create a different repo.** Inspect remote contents and history before any push. **Do not overwrite existing work.**

**Tasks:**

1. Confirm GitHub identity/access with `gh auth status` (or equivalent). Use existing auth, not pasted tokens. If `gh` unavailable, provide minimal setup steps. Never claim GitHub connection without verification.
2. The repository already exists and is private: verify access to `saud-ux/waqar`, the current default branch and history. If empty, initialize `main` via safe first push; if nonempty, preserve its history and use non-destructive commits/PRs. Never create `waqar-ios` or an unrelated repository.
3. Normalize `.gitignore`: `.build/`, `.swiftpm/`, `DerivedData/`, `.DS_Store`, `.idea/`, user state, `.env*`, key files, `.p8`, `.p12`, `*.mobileprovision`, secrets, upload archives and credentials. Respect required app assets and verified source fixtures.
4. Keep Phase 02–08 local package paths intact. Do not commit large redundant ZIP snapshots to source control unless there is a compelling reproducibility reason. Preserve approved source references and licenses.
5. Add `README.md`, `docs/PHASE_STATUS.md`, `docs/DECISIONS.md`, `docs/RELEASE_GATE_MATRIX.md`, concise `docs/DEVELOPMENT_ON_WINDOWS.md`.
6. Run secret scan and diff/size review. Stage and commit repository content; push to a non-destructive branch or approved empty `main` as appropriate. Use PR flow when repo already exists with history.
7. Verify remote files and default branch via actual GitHub response.

**PASS gate:** private GitHub repo accessible, source paths valid, no secrets or compiled caches committed, clean status, remote HEAD corresponds to recorded commit.

**Stop and report Phase 01.**

---

## PHASE 02 — Make the XcodeGen project deterministic and Mac-buildable

**Goal:** Prepare a real iPhone project without requiring local Xcode on Windows.

**Tasks:**

1. Start from `progressive/phase-08/WaqarXcodeStarter/project.yml` and `generate_project.sh`. Do **not** create a competing app from scratch.
2. Audit SwiftUI files, `@main`, Info.plist, `NSExtension`, WidgetKit, resources, asset catalog, app icon, package links, Swift compilation settings, `Embed & Sign` extension handling, runpath search paths, extension plist, iOS target and deployment constraints.
3. Resolve `Adhan` dependency compatibility by consulting current tag/package requirements. Do not blindly assume a version compiles.
4. Replace app placeholder `com.example.waqar` with **owner-registered `com.saudux.waqar`** (cross-check `vars.APP_BUNDLE_ID`). The widget ID is NOT registered yet; propose e.g. `com.saudux.waqar.widgets`, check availability with Apple and register it before signing. Never guess an App Group ID or claim it exists.
5. Set a reproducible runner script `scripts/ci_generate_project.sh`: install/locate XcodeGen, print selected Xcode version, generate project, list schemes, validate source paths and resources, fail loudly.
6. Pin Xcode selection in CI instead of relying on implicit latest. Check whether Apple requires a newer SDK at submission time; record verified Xcode version.
7. Create a compile-only stage with `CODE_SIGNING_ALLOWED=NO` for simulator, and capture the actual compiler errors for phase 03.
8. Fix project graph and manifest defects only. Do not disable WidgetKit or remove features to claim a clean build.

**PASS gate:** deterministic generation on a GitHub macOS runner; all expected schemes/targets appear; a real `xcodebuild` compile starts; any remaining errors are isolated and recorded (full green build occurs in Phase 03).

**Stop and report Phase 02.**

---

## PHASE 03 — Reliable GitHub Actions iOS CI (NO APPLE SECRETS)

**Goal:** A real simulator build and automated tests on macOS.

**Tasks:**

1. Create `.github/workflows/ios-ci.yml`: trigger PR and push to `main` (and any explicit working branches); run on supported `macos-26`; select a supported Xcode 26+ version and print it.
2. `actions/checkout` with least privilege. Install XcodeGen if needed; run project generation; resolve Swift packages; run safe lint/static checks; build `Waqar` scheme for a generic iOS simulator with code signing disabled; test packages and simulator tests available in the repo.
3. Address compile failures one by one and rerun CI. Avoid masking with `|| true`, missing-test fallbacks or vague green status. Distinguish standalone Swift package tests from actual iOS app/widget compilation.
4. Add practical simulator tests for route startup / notifications formatter / state storage / date boundaries / placeholder states, without relying on real location permission or Apple server access.
5. Capture logs and upload artifacts on failure, sanitize sensitive paths, add sensible timeouts and `concurrency`. Verify the workflow actually ran on GitHub.
6. Make build reproducible across reruns; do not use unaudited third-party scripts, privileged workflows, or secrets in PR jobs.

**PASS gate:** a real GitHub Actions run shows **successful** XcodeGen, successful iOS app + widget build, and all applicable tests passing. Provide workflow run URL, commit SHA, Xcode version, counts. If Xcode compilation fails, the phase is BLOCKED/FAIL, not PASS.

**Stop and report Phase 03.**

---

## PHASE 04 — Five screens, visual integrity, and local user state

**Goal:** Make the iPhone app navigable and correctly persistent using existing packages.

**Tasks:**

1. Keep the five approved Arabic RTL tabs and exact **C Light** artwork. Match the approved design references; do not create a new aesthetic.
2. Integrate Phase 02 local state (last ayah/page/scroll, multi-bookmarks, user-confirmed khatma pages, daily adhkar counters/history, prayer performed flag). Verify state across relaunch and date rollover, including time-zone changes.
3. Preserve honest unavailable-content states where official Qur'an text/adhkar is not yet cleared. Do not substitute generated religious content.
4. Add SwiftUI accessibility labels, minimum touch targets, Dynamic Type handling, dark/system appearance behavior consistent with the palette, Arabic layout tests.
5. Add unit/snapshot/UI tests feasible on CI; screenshots or simulator recordings should reflect **actual simulator output**, not static concept images labeled as app screenshots.
6. Compare protected asset hashes to Phase 00 baseline; all changes to protected assets must be explicitly approved.

**PASS gate:** real CI simulator build/test green; five tabs navigate; persistence tests green; protected assets/text unchanged; honest feature availability.

**Stop and report Phase 04.**

---

## PHASE 05 — Trusted religious content, reciter catalog and audio integration

**Goal:** Integrate data already audited without inventing religious text or music/audio rights.

**Tasks:**

1. Integrate official Qur'an data only after obtaining the actual official Hafs dataset and validating count, page, surah, ayah, juz and integrity checks. If it is unavailable, keep importer ready and mark Qur'an reading blocked. Do not replace official text with model-generated verses.
2. Audit the Phase 04 Hisn al-Muslim-derived adhkar entries, repetition counts, hadith references, and reuse permission. Only approved entries can become visible in release builds.
3. Use Phase 03 MP3Quran catalog package to display only actual available surahs. Do not assume every chosen reciter has a complete mushaf; keep عمر بن ضياء as selected even if no verified complete recording source is found.
4. Integrate the Phase 06 audio library and actual AVPlayer adapter. Distinguish rights to stream, download for offline use and bundle/redistribute. Implement safe cancellation, storage limits, offline fallback and clean failures.
5. Do not bundle adhan by ناصر القطامي or ياسر الدوسري until rights are documented. Allow a licensed/system fallback. iOS custom notification sounds must respect Apple duration/format rules; full adhan audio is in-app playback, not a promise of unlimited full-duration background notification sound.
6. Add source/version/license manifest and test matrix; avoid silent requests to expensive external backends.

**PASS gate:** only cleared text/audio rendered; all other cases clearly marked unavailable; code tests and simulator builds green; no missing audio falsely displayed as playable. Full source/rights clearance can remain a **separate blocked production gate** and must be stated.

**Stop and report Phase 05.**

---

## PHASE 06 — Prayer times, travel-aware location, reminders and privacy

**Goal:** Integrate true prayer-time computation and the ten locked notification templates.

**Tasks:**

1. Use the approved Saudi calculation setting and the vetted Adhan Swift library; verify with published official Saudi schedules for several dates/cities and boundary cases, documenting any expected adjustments/calculation-method differences.
2. Correct time-zone/DST behavior. Compute last third from Maghrib to **next day's Fajr**. Do not send Ramadan iftar reminder without day eligibility or clear user selection.
3. First launch shows Home, then gentle location choice. Respect actual CoreLocation staged request limitations. While Using refreshes on foreground; Always updates using permitted background/significant-change mechanisms, not continuous high-cost GPS. Manual city and denied-location paths work.
4. Iqama is **user-configured**; no invented local mosque iqama. Only schedule if configured. Display exact approved iqama body `حان موعد الإقامة، الصلاة الصلاة.`
5. Include notification permission onboarding without confusing notification permission and location permission. All 10 approved templates are copied from config and checked against canonical tests.
6. Schedule conservatively below iOS pending notification cap, deduplicate by deterministic IDs, replace when city/date/timezone/settings change, handle denied permissions and daylight changes. Do not assert that notifications will always arrive exactly on the second.
7. Privacy rationale and settings strings in Arabic. No unneeded logging of precise coordinates or location history.

**PASS gate:** correctness tests and simulator CI green; notification strings identical to approved config; location permission paths and manual location tested as far as simulator supports. Real travel/device notification observations remain a documented device-test gate.

**Stop and report Phase 06.**

---

## PHASE 07 — Widgets, App Groups, deep links, and release-capable iOS build

**Goal:** Complete all ten supported widget configurations without mock values.

**Tasks:**

1. Ensure 4 small, 2 medium, 1 large, and 3 Lock Screen WidgetKit configurations compile, preview, support Arabic RTL and appropriate placeholder/relevance content.
2. Register one real App Group with Apple for both app and widget extension; set entitlements and shared data reader/writer correctly. Change `WaqarWidgetStorage.appGroup` to the registered value only after confirmation.
3. Use appropriate WidgetKit timeline refresh behavior and system date-countdown text. Do not create live compass widget or promise per-second custom refresh; qibla widget is a shortcut to in-app live compass where implemented.
4. Deep links and URL scheme `waqar://` navigate correctly; test malicious/deformed routes and missing state gracefully.
5. Add device/simulator availability notes and snapshot tests where reliable. Confirm extension signing entitlements match app group.

**PASS gate:** simulator app/widget builds and tests green; App Group and extension config can be signed; widget count and display content tested; missing-data states are accurate.

**Stop and report Phase 07.**

---

## PHASE 08 — Apple provisioning prerequisites (owner-assisted; NO UPLOAD YET)

**Goal:** Make signing possible without exposing Apple secrets.

**Tasks:**

1. Generate `docs/TESTFLIGHT_SETUP_WINDOWS_AR.md` with screenshots-free, precise owner steps for App Store Connect and Apple Developer webpages.
2. Verify existing Apple Developer membership and Team ID using `vars.APPLE_TEAM_ID`, owner-registered **app Bundle ID `com.saudux.waqar`** via `vars.APP_BUNDLE_ID`, and the pre-existing App Store Connect app record named `وقار` with SKU `WAQAR-IOS-001`. Configure a separate registered widget bundle ID, required App Group and matching entitlements. **Do not recreate the existing app record.**
3. Reuse the existing `Waqar-TestFlight` App Store Connect **Team API key** (App Manager), identified by existing repository secrets `ASC_KEY_ID` and `ASC_ISSUER_ID`. Do not create another key. Guide owner to download `.p8` **once**, store a private backup outside the repository, and add its full PEM contents as `ASC_PRIVATE_KEY` repository secret. Do not ask to paste its contents into chat or the project.
4. Help create/import Apple Distribution signing certificate with its private key as a `.p12`, plus secure p12 password. Generate provisioning profiles for **both app and Widget extension** using correct App IDs/capabilities and certificate.
5. Document and **reuse current GitHub Actions names exactly**:

   | Name | Type | Purpose / status |
   |---|---|---|
   | `ASC_ISSUER_ID` | GitHub **Repository Secret** | App Store Connect API issuer — already added |
   | `ASC_KEY_ID` | GitHub **Repository Secret** | `Waqar-TestFlight` API key ID — already added |
   | `ASC_PRIVATE_KEY` | GitHub **Repository Secret** | Complete `.p8` PEM contents — still pending |
   | `APPLE_TEAM_ID` | GitHub Repository Variable | Apple Team ID — already added |
   | `APP_BUNDLE_ID` | GitHub Repository Variable | `com.saudux.waqar` — already added |
   | `WAQAR_WIDGET_BUNDLE_ID` | GitHub Repository Variable | Widget ID, once registered and confirmed |
   | `WAQAR_APP_GROUP_ID` | GitHub Repository Variable | Shared App Group ID, if approved and registered |
   | `APPLE_DISTRIBUTION_P12_BASE64` | GitHub Secret | Base64 `.p12` with signing private key, once securely generated |
   | `APPLE_DISTRIBUTION_P12_PASSWORD` | GitHub Secret | `.p12` password, once generated |
   | `APP_PROVISIONING_PROFILE_BASE64` | GitHub Secret | App Store distribution profile, if manual signing requires it |
   | `WIDGET_PROVISIONING_PROFILE_BASE64` | GitHub Secret | Widget distribution profile, if manual signing requires it |

   Choose and document one secure certificate/profile installation method compatible with GitHub Actions. Do **not** invent, duplicate, rename or migrate existing Apple API secrets. If a different tooling convention is necessary, map it explicitly within the workflow without requiring the owner to recreate secrets. Avoid storing signing private keys in repo Variables. The protected environment is called `testflight`, with the selected branch pattern `main`; existing repository secrets remain usable by jobs targeting the environment. Do not enable automatic deployment before first successful manual upload and separate owner approval.
6. Create `docs/APPLE_SIGNING_AND_SECRETS.md` and a **non-secret** validation script that reports whether required names exist (not values) and checks plausible ID formats.
7. Check App Store Connect export-compliance/test information fields; decide encryption metadata based on the actual app's cryptographic features, **never blindly set a false statement**.

**PASS gate:** app/team/extension/group identifiers confirmed, secret names configured (values not displayed), valid distribution cert/profile for both targets, App Store Connect app record created, documentation complete. If owner action not done: BLOCKED, no upload.

**Stop and report Phase 08.**

---

## PHASE 09 — Secure signed archive and IPA (NO TESTFLIGHT UPLOAD YET)

**Goal:** Demonstrate a real successful App Store distribution archive in GitHub Actions.

**Tasks:**

1. Create `.github/workflows/testflight.yml` initially with **manual `workflow_dispatch` archive mode only** (no automatic upload), scoped to protected `main` and protected `testflight` environment.
2. Require a successful simulator/CI job in the same trusted workflow or appropriately verified trusted status. Never import signing in PR jobs or from untrusted refs/artifacts.
3. On macOS runner import signing certs in temporary keychain, install/download correct provisioning profiles for both app and widget, generate project, build Release with signing, archive, then export App Store distribution `.ipa` with explicit `ExportOptions.plist` mapping for both IDs.
4. Confirm `codesign`, `embedded.mobileprovision`, entitlements, extension inclusion, app icon, bundle version and Info.plist. Make unique and increasing build number for each **upload attempt** (not only each main commit); prefer a verified monotonic scheme or query last ASC build, and account for reruns.
5. Avoid logging secrets; don't publish signed IPA to untrusted artifacts. If storing, use short retention/restricted artifact access. Clean ephemeral keychain/material after job.
6. Fail loudly and keep sanitized logs of signing/archive/export issues. Do not bypass failures via unsigned ad-hoc distribution.

**PASS gate:** GitHub Actions visibly produced a signed App Store `.ipa` with embedded signed widget, successfully passed archive/export verification. **No claim of TestFlight upload yet.**

**Stop and report Phase 09.**

---

## PHASE 10 — First MANUAL upload to internal TestFlight

**Goal:** First verified iPhone-installable internal beta, without public release.

**Tasks:**

1. Extend `testflight.yml` `workflow_dispatch` with guarded `action: upload` after archive tests. Use maintained Apple Actions (e.g., `Apple-Actions/upload-testflight-build@v5`) or verified `xcrun altool`/Fastlane compatible with selected Xcode. Use API key authentication, no Apple ID password in source.
2. Verify App Store Connect app record, exact bundle ID, export compliance answers, valid build number, supported Xcode and tester information.
3. Upload IPA. Distinguish the step's three states: **upload accepted**, **Apple processing**, **available to internal testers**. A successful upload does NOT mean processing/testing is completed.
4. Do not auto-enroll external testers or request beta review unless directed. Have owner create an **internal** tester group. First build assignment may require owner actions; report exact step. If automatic internal group distribution is available, verify it rather than assuming.
5. Provide install steps for iPhone's TestFlight app and collect first-run crash/permission/Arabic RTL/widget checks from real device, not fabricated reports.
6. Mark unreviewed religious content as unavailable in this beta; never show invented content to pass review. If build cannot safely deliver an honest beta, stay BLOCKED and explain.

**PASS gate:** actual App Store Connect record shows the build processed and available to internal testers and an owner can install through TestFlight (or a documented owner-only invitation is pending, in which case mark BLOCKED until verified). Record Apple build number, uploaded workflow URL, screenshot/reference if available. No claim of App Store release.

**Stop and report Phase 10.**

---

## PHASE 11 — Owner-approved auto-deploy on main

**Goal:** Deploy new **tested** main builds to internal TestFlight automatically, safely and cost-consciously.

**Precondition:** Owner has explicitly approved automatic uploads **after Phase 10**, first manual upload succeeded, workflow trusted, signing complete.

**Tasks:**

1. Keep two separate workflows: `ios-ci.yml` for all PR/main test builds **without secrets**, and `testflight.yml` for releases with signing secrets. `testflight.yml` supports `workflow_dispatch` always. Enable `push` to protected `main` only if `vars.TESTFLIGHT_AUTO_DEPLOY == 'true'` and owner approval is documented.
2. Use explicit protected environment `testflight`, branch restriction `main`, scoped credentials, sequential concurrency for releases (do **not** cancel active uploads blindly), and a gate verifying required build/tests green in the same trusted commit.
3. Ensure no PR/fork code is executed with deployment secrets; don't use unsafe `pull_request_target` patterns.
4. Generate unique monotonic `CFBundleVersion`; avoid duplicate uploads on reruns. Mark release notes `What to Test` from actual changes, sanitized of internal secrets.
5. Report success by commit SHA, workflow run URL, ASC build ID/version, upload/processing status. GitHub Actions success alone may not mean TestFlight processing is complete; follow up only if automation actually reads ASC processing status.
6. Keep a straightforward pause switch (`TESTFLIGHT_AUTO_DEPLOY=false`) and manual retry procedures in `docs/TESTFLIGHT_OPERATIONS.md`.
7. Minimize macOS CI usage: shallow git fetch where safe, targeted paths filters that don't accidentally skip changed shared dependencies, appropriate caching, concurrency, nonduplicated workflows, timeout and cost monitoring.

**PASS gate:** a new protected-main commit triggers a real verified upload (without a manual action), all checks green, and build visible in TestFlight after processing. Pause switch tested or otherwise verified without requiring a second paid build solely for testing.

**Stop and report Phase 11.**

---

## PHASE 12 — Beta hardening, QA, legal release gates and final handoff

**Goal:** Make ongoing iteration safe, reproducible, and maintainable, while transparently identifying what remains for public App Store launch.

**Tasks:**

1. Run full existing tests (Swift packages, simulator integration, widget extension, release signing path), compare approved asset/text hashes, check accessibility, Arabic copy, crash-free beta behavior and versioning.
2. Create a release matrix for source provenance/rights: Qur'an complete and verified; adhkar verified and reusable; audio license per action; compliant notification sounds; usage disclosure; privacy policy and data collection declaration; export compliance; Apple App Review readiness.
3. Ensure travel behavior, notification scheduling after timezone/city change, App Groups data sync, offline download lifecycle, device orientation/layout and low-storage conditions are tested. Clearly distinguish simulated tests from physical-device tests.
4. Document known product gaps (e.g., official Qur'an dataset import if not done, manually selected iqama, optional features); block any feature that would imply false religious accuracy.
5. Write `README.md`, `docs/DEVELOPMENT_ON_WINDOWS.md`, `docs/TESTFLIGHT_SETUP_WINDOWS_AR.md`, `docs/TESTFLIGHT_OPERATIONS.md`, `docs/RELEASE_GATE_MATRIX.md`; provide repo URL, Actions URLs, TestFlight status and unresolved checklist.
6. Report real CI/runtime charges if accessible; otherwise document where the owner sees billing. No unsupported $0 guarantee.
7. Explain daily owner workflow: Claude Code → commit/PR → CI → merge to main → TestFlight → owner tests iPhone. Include rollback and disable-auto-deploy steps.
8. **Do not submit to the public App Store**; only produce an App Store release readiness checklist for a later owner decision.

**PASS gate:** build-and-upload pipeline verified, documents complete, decisions/assets preserved, remaining issues honestly labeled, safe manual/auto routes documented.

**Stop and provide final project handoff.**

---

# SECTION C — UNIVERSAL PHASE REPORT TEMPLATE

At the end of **EVERY** phase, use the following output format (with actual evidence only):

```md
# WAQAR — PHASE XX REPORT

Status: PASS | BLOCKED | FAIL
Git commit: <actual SHA or NOT COMMITTED>
Branch: <actual branch>
GitHub repo: <verified repository URL or NOT YET CONNECTED>
CI run: <verified run URL or NOT RUN>

## Completed changes
- ...

## Tests performed (real results)
| Command / GitHub job | Environment | Result | Evidence |
|---|---|---|---|

## Approved assets / decisions
- SHA256 comparison: PASS | FAIL | NOT CHECKED
- Notifications: EXACT MATCH | ...
- Brand icon: UNCHANGED | ...

## Remaining blockers and owner actions
- None / precise steps (no pasted secrets)

## Cost / security changes
- ...

## Phase exit gate
- PASS | BLOCKED | FAIL — why

## Next recommended owner message
`Proceed to PHASE XX`
```

Do not fabricate any identifier, test number, checksum, GitHub run, build, TestFlight link, rights permission, or successful installation. If there's no evidence, say so clearly.

---

# SECTION D — OWNER'S COPY/PASTE COMMANDS (ONE PHASE AT A TIME)

**Initial message to Claude Code:**

```text
Open and read WAQAR_CLAUDE_CODE_GITHUB_TESTFLIGHT_PHASED_MASTER_PROMPT.md and the complete WAQAR Phase 08 source. Follow SECTION A as permanent instructions. Start PHASE 00 ONLY. Inspect and report actual evidence. Do not execute PHASE 01 or beyond yet. Never invent successes and preserve all approved decisions.
```

Then, one message per phase:

```text
Proceed to PHASE 01 only. Follow SECTION A, the PHASE 01 requirements and the prior phase report. Do not advance beyond PHASE 01 until its exit gate is PASS.
```

Change `01` to `02`, `03`, etc., after you have reviewed the last report. If a phase is blocked, use:

```text
Continue resolving only PHASE XX blockers. Re-run its exit tests and update docs/PHASE_STATUS.md. Do not start later phases until this phase is genuinely PASS.
```

**When to pause for human action:** Only for truly required things such as GitHub authorization, bundle ID ownership, Apple API key/certificates, enabling GitHub Secrets/Environment, cost threshold approval, first upload authorization, or automatic-upload opt-in. Otherwise, make reasonable engineering decisions within the locked approved scope and keep moving within the current phase.

**Before PHASE 10:** The owner must explicitly say the first TestFlight upload is authorized and have completed the secure signing setup.

**Before PHASE 11:** The owner must explicitly say to enable automatic uploads from protected `main`.

---

# SECTION E — VERIFIED OFFICIAL REFERENCE LINKS

Claude Code should open and reverify these before implementation; pinned versions may have changed since this document was written.

1. Apple Actions official-ish example iOS workflow and secrets: https://github.com/Apple-Actions/Example-iOS
2. Apple Actions upload TestFlight documentation: https://github.com/Apple-Actions/upload-testflight-build
3. Apple Actions signing certificate import: https://github.com/Apple-Actions/import-codesign-certs
4. GitHub macOS 26 runner availability: https://github.blog/changelog/2026-02-26-macos-26-is-now-generally-available-for-github-hosted-runners/
5. App Store Connect upload requirements (including Xcode 26+ for iOS builds): https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/
6. Create App Store Connect app record: https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app/
7. Internal TestFlight testers: https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/
8. App Store Connect/TestFlight overview: https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/
9. GitHub Actions billing and private repo minutes: https://docs.github.com/en/actions/concepts/billing-and-usage
10. GitHub Actions secret/security guidance: https://docs.github.com/en/actions/reference/security/securely-using-pull_request_target

---

**Final instruction to Claude Code:** Build WAQAR faithfully and ship verified, reproducible iOS beta builds without a local Mac. The metric of success is **real GitHub Actions evidence and an actual available internal TestFlight build**, not a README declaring success. Never sacrifice correctness, religious source integrity, user privacy, security, or approved design to get a green checkmark.
