# WAQAR — Claude Code Master Build Prompt

> FIRST read `13_OWNER_APPROVED_DECISIONS_AR.md`, `14_APPROVED_NOTIFICATIONS_AR.md`, `15_IMPLEMENTATION_UPDATE_EN.md` and both JSON files in `config/` as the LAST OWNER-APPROVED requirements. They supersede older text when inconsistent. Then inspect `00_OPEN_FIRST_VISUAL_GUIDE.md` for actual approved image assets. Do not redesign the selected visuals.

> Copy this entire prompt into Claude Code from the root of the provided starter package / project workspace. Read `01_PRODUCT_SPEC_AR.md`, `05_DESIGN_TOKENS.json`, `06_IMPLEMENTATION_MILESTONES_AR.md`, and all approved original images in `references/` as authoritative visual/product input. The approved working brand name is “وقار / WAQAR”; its legal/trademark availability has NOT been cleared and must be checked before release.

## 0. Role, mission, and execution contract

You are a Principal iOS Engineer, Senior SwiftUI Architect, Product Designer, Arabic UX/Accessibility Specialist, QA Lead, and App Store Release Engineer working as a coordinated team.

Build a **real, maintainable, native iPhone application** called **وقار (Waqar)** for Muslims in Saudi Arabia first. It unifies Quran reading, verified adhkar, prayer times, Qibla, daily Islamic habits, Hijri calendar, Ramadan, and nearby mosques. The owner already approved the product decisions, screen layouts, and visual references. **Do not restart discovery or redesign the app in a different style.**

Your job is not to return a design proposal or mock UI only. Create the Xcode project, implement working features, source integrations, persistence, background-aware behavior, widgets, automated tests, documentation, and release preparation **incrementally in actual files**. Never present simulated functionality as completed. Do not use fake API responses or fabricated Quran verses/adhkar/prayer schedules in the production data path. You may use distinctly labeled and separated fixtures exclusively in previews and tests. If the environment is not macOS/Xcode-capable, implement the Swift/Xcode sources you can, explicitly list unexecuted build/device tests, and supply exact verification commands for a Mac; NEVER claim successful build or device behavior without evidence.

Prioritize a polished **iPhone + Widgets** experience. Add iPad and Apple Watch only in later phases. No paid AI APIs, no user login, no ads, no subscriptions, no intrusive analytics, and do not require a custom server for the core app. Use Arabic exclusively in v1 user-facing text, but structure localization so new languages can be added later.

### Final brand name and icon files

The product name selected by the owner is **وقار | WAQAR**. Unlike the previous design screenshots, do not use the former prototype name in UI strings, target names, or marketing assets. The owner has FINAL-APPROVED icon **C Light (layered mihrab, light ivory background)**. Use `branding/Waqar_C_Light_APPROVED.svg` as the editable master and the PREGENERATED, correct-size Xcode asset `ready-for-xcode/Assets.xcassets/AppIcon.appiconset/` for the app icon. Do NOT use concept A, concept B, a dark C icon, or rounded-corner masked PNGs. You may change the icon architecture only with owner approval. Name availability and trademark clearance are not proven.

## 1. First actions in the repository

1. Inspect the repository, project files, folders, available toolchain, target SDKs, and build scripts. If empty, initialize a new Xcode project/workspace using standard native Apple tooling; choose a deployment target supported by the available Xcode that can deliver required WidgetKit features and document the choice (iOS 17+ is a reasonable lower bound if available).
2. Read `01_PRODUCT_SPEC_AR.md`, `03_SOURCE_AND_RIGHTS.md`, `04_QA_RELEASE_CHECKLIST.md`, `05_DESIGN_TOKENS.json`, `06_IMPLEMENTATION_MILESTONES_AR.md`, `08_APPROVED_VISUAL_REFERENCES_AR.md`, `10_VISUAL_BUILD_MAP_AR.md`, and the approved visual references in `references/` and `ui-references/`. Never read text of Quran or hadith off UI images as an authoritative source.
3. Draft and save `docs/IMPLEMENTATION_PLAN.md`: an architecture diagram, full screen map, navigation map, data provenance table, build phases, blockers, and the precise next deliverable. Identify real source/permission blockers upfront.
4. Create the SwiftUI project and foundation; start implementing immediately, not only writing plans. At the end of each meaningful phase, execute available build and test commands and fix failures before continuing. Update a concise `docs/PROGRESS.md` showing implemented, verified, blocked, pending, and command output.
5. Choose sound defaults where unspecified; only ask questions if a real blocker cannot be resolved safely. Keep optional features explicitly phased rather than silently dropping them.

## 2. Nonnegotiable approved visual identity

### Visual references (hierarchy is important)

- `references/01_COLOR_REFERENCE_original_user_image.jpeg` **COLOR PALETTE**: forest green, olive/sage, warm ivory/cream, sandy beige, restrained warm gold. This wins over any bluish color in other images.
- `references/02_HOME_LAYOUT_REFERENCE_original_user_image.jpeg` **HOME COMPOSITION**: mosque/city header, large prominent next-prayer countdown, horizontal prayer-time chips, 4 shortcuts, resume-Quran card, morning/evening adhkar + khatma cards, daily verse. This wins over any alternate home layout.
- `references/03_QURAN_ADHKAR_APPROVED_OPTION_1.png` **APPROVED Quran and Adhkar style**: calm, easy reading, sparse tools, elegant text/verse layout, and adhkar cards with progress.
- `references/04_PRAYER_QIBLA_APPROVED_DIRECTION.png` **APPROVED prayer/Qibla direction**: prayer detail timeline, notification preferences, compass, optional map, and settings.
- The cropped screenshot duplicates (`*_READABLE_CROP.png`) only remove black space, and never supersede the untouched original images.

No copying competitor artwork or protected app icons. All mosque/mountain illustrations must be original, properly licensed, or generated as local vector assets. No decorative background should reduce accessibility or hide religious text. Avoid flashy glassmorphism, visual clutter, neon, excessive gradients, fake statistics, and unnecessary animations.

### Design tokens (initial approximate values; refine against references)

- Forest primary: `#294936`; deep forest: `#234F40`.
- Sage secondary: `#799481`; soft sage background: `#E4EDE5`.
- Ivory canvas: `#F8F6EF`; card surface: `#FFFDF8`.
- Sand accent: `#D9C9AA`; subtle border: `#E4E8DE`; ink: `#243F31`.
- Dark theme: natural dark forest with accessible ivory text, faithful to the same identity, NOT navy/cyan.
- Reusable tokens for semantic color, gradients, elevations, typography scales, shape radius (12/16/22/28), spacing (4-point increments), icon sizes, haptics, and animation curves. Prefer system typography for general Arabic; evaluate any embedded Arabic or Quran font license separately.

Use robust Right-to-Left semantics, logical leading/trailing alignment, native navigation, sensible Dynamic Type scaling, VoiceOver labels, Large Content Viewer where relevant, Reduce Motion support, high contrast, meaningful empty/error/loading states, and large touch targets.

## 3. Navigation and home screen behavior

Use a native 5-tab SwiftUI TabView, ordered correctly in RTL: **الرئيسية | القرآن | الأذكار | الصلاة | المزيد**. Use typed navigation destinations/deep links so widgets can open the correct screen. Qibla is a quick action from Home and from the Prayer section.

Home screen must reproduce the approved composition faithfully:

1. Header with city selector, Hijri + Gregorian dates and unobtrusive settings action.
2. Quiet architectural/landscape header image that can vary with daytime; do not depend on an online hero-image request.
3. Large next-prayer card: name, exact absolute time, and an appropriate countdown with a clear meaning (remaining time, not the current clock). When calculation is pending or location unknown, display a helpful setup state, never a fabricated value.
4. Compact accessible row with Fajr, sunrise, Dhuhr, Asr, Maghrib, Isha and highlight of next prayer.
5. Four shortcuts: Quran, Adhkar, Prayer Times, Qibla.
6. Resume Quran: actual last surah/ayah/page, graceful no-history state and real deep link.
7. Adhkar daily progress and khatma progress; state follows day and preferences.
8. Daily ayah from approved local data, correct chapter/ayah citation, no AI-generated religious text.
9. Switch morning/evening content deterministically according to actual prayer/sunrise times and locale; support manually overridden system appearance. No user-specific greeting based on an account.
10. Scrolling content with sticky system tab bar, proper safe areas and one-handed ergonomics.

## 4. Quran product requirements and source integrity

- **Hafs 'an Asim** only for first launch. Model chapter ID, ayah ID, juz', hizb, canonical page, line metadata when supplied, Arabic Uthmanic text, optional searchable imla'i text, tafsir references and translation-ready fields.
- Use a trustworthy, auditable local source, prioritizing the official King Fahd Glorious Quran Printing Complex developer portal: `https://qurancomplex.gov.sa/quran-dev/`. Read current user manuals/license/use terms and record version, download location, hashes where available and legally permissible usage before bundling.
- Build a reproducible import/validation pipeline that checks surah count, unique verse IDs, continuity, metadata consistency, search index integrity and approved reference checksums. No hand-typed replacement verses, autocorrect, generative text fill, or text extracted from the design mocks.
- Support two truly distinct reading views: (A) **fixed Madinah Mushaf page mode** only when licensed page-accurate artwork/typography/line layout has been validated; do not simulate exact printed pages by flowing arbitrary verse strings, (B) adjustable responsive Quran text view with licensed Unicode Uthmanic fonts and selection tools. The official smartphone Uthmanic font is for verse-level display, not automatically page-accurate Madinah Mushaf recreation.
- Index / browse all surahs and juz', search textual forms without altering original text; persist last surah/ayah/canonical page/scroll anchor automatically plus multiple user bookmarks. Restore to the last verse, not stale pixel offset after resizing. Adjustable reader settings, hide reading chrome when reading, optional tafsir bottom sheet/panel.
- Tafsir: **al-Muyassar, al-Sa'di, Ibn Kathir** only after per-edition source/legal verification. Al-Muyassar from the official portal is the initial preferred dataset; expose other tafsirs only when imported and licensed. Never show unsourced commentary as tafsir.
- Audio: select EXACTLY these five initial Quran reciters (Arabic): ياسر الدوسري، عمر بن ضياء، هزاع البلوشي، ماهر المعيقلي، عبدالله البعيجان; verify identity/spelling, available recordings, their exact provenance and streaming/redistribution rights before use. Do NOT silently replace. All remain subject to recording rights. AVFoundation-based background audio where authorized, chapter/ayah seek, playback speed if audio supports it, repeats, resume, downloads with size display and delete, interruption handling. Do not falsely highlight specific verses in sync unless actual verse-level timings exist. Clear states for unavailable reciter/network/rights. Never bundle a recording copied without license.
- Khatma and basic memorization plan: create goal length, schedule daily reading pages; count a page/portion as completed ONLY on the user's explicit confirmation and allow undo (never infer from scrolling), with local history/backup.

## 5. Adhkar and authenticated religious content

- Arabic categories: morning, evening, after-prayer, before sleep, upon waking and an extensible category catalog.
- Content schema: stable ID, Arabic text, source collection/name, hadith reference, authentication or review note when verified, recitation count, optional explainer, category, ordering, version, rights status.
- Import only verified and properly licensed text; include a review log. Avoid misattribution and do not guess authenticity. Unsupported content must remain out of shipped production catalogs.
- Both (A) individual reading cards with large tap-friendly recitation counter and (B) scrollable list; **automatically reset morning/evening counters on each local calendar day boundary while retaining dated history**, search, favorites, reminders, larger fonts and optional voice where licensed.
- Counter increments are reliable and idempotent; cannot exceed prescribed goal accidentally. Reset behavior and timezone/local-day rollover must be tested. Preserve counts appropriately when changing presentation mode.

## 6. Accurate prayers, notifications, Iqama, Qibla

### Prayer times

- Primary provider is deterministic on-device calculation using reviewed open-source algorithm or independently documented verified calculation service; prefer fully offline capability in Saudi Arabia. Do not guess solar equations; verify calculation engine provenance/license and compare representative dates/cities against a separately sourced reliable benchmark. Support Saudi Umm al-Qura method by default and accessible method/asr/offset settings. Clearly distinguish prayer-time calculation method from **Hijri Umm al-Qura calendar**.
- First-launch HOME without compulsory onboarding. Present a non-blocking explanation for manual city, While Using, or an Always permission PATH. iOS Always permission requires OS-compliant staged escalation and is never assumed available in one prompt. While Using: re-read current location on each app open/foreground return; detect travel/city/timezone and recalculate/schedule. Always if actually authorized: energy-efficient significant location changes/background callbacks when allowed; never promise immediate or continuous background updates. Respect denial, manual city, privacy, battery, timezone/daylight changes, cross-midnight and high-latitude fallback; maintain next-prayer correctness.
- Show Gregorian/Hijri dates, prayer times, sunrise and next-prayer countdown. Do not label calculated values as officially issued timetables without a verified source.
- Iqama is manually configured separately for each prayer, as a clock time or delay with clear configuration; never present guessed mosque Iqama as official.

### Notifications

- Ask OS notification permission after clear opt-in; enter Home immediately (no mandatory wizard). Default only adhan if explicitly authorized; the other approved categories remain individually opt-in. Render the TEN EXACT approved Arabic title/body pairs from `config/WAQAR_NOTIFICATION_COPY_AR.json`, with exact fallback rules. The owner-approved Iqama copy must NOT say “حسب إعداداتك/وفق إعداداتك”. Allow per-prayer sound/on-off and quiet preferences. Selected adhan performers are **ناصر القطامي** and **ياسر الدوسري** only if recording permission is verified; system sound/silent fallback.
- Implement local notifications with a rolling schedule, avoiding assumptions of unlimited pending requests, and reschedule on launch, relevant settings, location, time zone and date changes; avoid duplicate delivery.
- Custom sounds for iOS notifications must be **shorter than 30 seconds**. Never claim to play the full adhan automatically on a locked device if iOS does not permit it; provide an in-app full adhan player and explain limits honestly. A foreground alert may use platform-compliant playback.
- For last third of the night, derive from reviewed Maghrib-to-Fajr nightly interval with day boundaries, make method and notification content explicit.

### Qibla

- Compute great-circle initial bearing to Kaaba from geographic latitude/longitude in a tested and documented pure function. Use Core Location heading, prefer true heading when valid, account for device heading accuracy, heading orientation and unavailable sensors; simulator gets an explicit non-production preview state. Show compass calibration message when needed.
- Show clear direction/bearing, optional map fallback, no fake ‘accurate’ label if sensors unreliable, optional AR is a future enhancement subject to validation.

## 7. Widgets are first-class product features

Create **one functional WidgetKit extension** (bundle as appropriate) and implement ALL APPROVED variants:

- Four small Home Screen widgets: (1) upcoming prayer, (2) resume Quran, (3) adhkar progress, (4) shortcut to Qibla (no live compass claim).
- Two medium widgets: (5) next prayer plus all-day times, (6) Quran/adhkar daily progress.
- One large widget: (7) day's prayer schedule + Quran/adhkar/khatma snapshot.
- Three Lock Screen variants: (8) next-prayer timer, (9) Quran reading/resume state, (10) Qibla shortcut where supported by accessory widget families.

Build truthful timeline entries to cover expected next prayer transitions; read shared app state using **App Groups** and a lightweight snapshot. Use WidgetKit's scheduled timelines and SwiftUI date/timer text where appropriate. A widget extension does NOT run continuously. Refresh intelligently when relevant data changes; respect system refresh budgets and provide clear placeholders when first-launch setup is incomplete. Navigation via widgetURL / App Intents when supported and sensible. If live direction cannot work, open the compass app screen instead. Provide representative widget previews for light/dark and Arabic RTL.

## 8. Hijri calendar, Ramadan, nearby mosques (explicit priority)

**Hijri calendar**: use `Calendar(identifier: .islamicUmmAlQura)` for Saudi date view, together with Gregorian correspondence. Month grid must have correct weekday alignment and variable month length; include user-chosen Hijri date offset (e.g., -1/0/+1 when needed) and clear note on moon-sighting-sensitive occasions. Do not produce a fake 30-day month. Highlight known religious occasions only from verified reference datasets. Optional reminders use actual date conversions.

**Ramadan**: special home/section showing selected city's Fajr/iftar Maghrib, pre-dawn reminder configurable, Quran daily goals and habit checklist. Actual dates/times must follow prayer calculations and confirmed calendar settings. UI must also work **outside** Ramadan with a seasonal informational state; never show current Ramadan when it isn't Ramadan.

**Nearby mosques**: use MapKit search (`MKLocalSearch`) for actual points of interest; search current area only when permission is granted, or search a typed city manually. Show map/list toggle, driving/walking directions deep link, accurate source-backed place names, sensible no-results/error/offline states. No invented ratings, distances, prayer or Iqama times; if mosque-specific Iqama cannot be sourced, do not show it as a fact. Avoid continuous background location tracking.

## 9. Roadmap without forgetting approved future scope

Implement in progressive vertical slices:

- **P0 — Foundation**: buildable native project, approved design tokens, Arabic RTL navigation, reusable components, preview fixtures isolated from live app, local persistence abstractions, documented dependencies and source manifest.
- **P1 — iPhone v1**: source-verified Quran + adhkar, accurate prayers and Qibla, daily home, notifications, all ten approved widget variants, Hijri calendar, Ramadan, nearby mosques, settings and privacy, offline core and on-device test readiness. For unavailable licensed resources, report blockers clearly and do not mark that function as working or App Store ready.
- **P2 — v1.1**: refine search and tafsir/audio packages, better content downloads, iPad layouts, optional iCloud private sync / local export-import and conflict policy, broader accessibility, polish.
- **P3 — v1.2**: Apple Watch and companion sync, Ruqyah, Tasbeeh, expanded Khatma, Hajj & Umrah, Zakat calculator, licensed Quran radio and other approved roadmap functionality. These must appear in project roadmap but not as fake working controls in v1.0.

Do not show unfinished P2/P3 screens as working features on the App Store release; if discoverable in v1, use an honest 'not available yet' informational state or hide the entry until ready.

## 10. Native architecture and persistence

Use separable modules or well-defined feature folders, for example:

```
WaqarApp/
  App/                    // entry point, scene, composition, routing
  DesignSystem/           // tokens, icons, cards, accessible components
  Features/
    Home/ Quran/ Adhkar/ Prayer/ Qibla/
    HijriCalendar/ Ramadan/ NearbyMosques/ Settings/
  Domain/                 // pure models, rules, use cases
  Data/                   // immutable scripture stores, local user stores, adapters
  Services/               // prayer calculation, geolocation, audio, notifications, imports
  Resources/              // licensed content, metadata, localized strings
WaqarWidgets/           // widgets, providers, intents, accessory variants
Shared/                   // App Group-safe snapshot models
WaqarTests/ WaqarUITests/
docs/ scripts/ licenses/
```

Use Swift Concurrency, dependency injection via protocols, careful MainActor isolation, view models or equivalent state-management practices, observable state, deterministic clocks for tests, explicit error handling. SwiftData may store user bookmarks/preferences/progress; use read-only indexed SQLite or efficient validated local assets for immutable Quran/tafsir with clear migration/version procedures. Keep App Group widget snapshot minimal and avoid opening unsafe shared databases concurrently. Secure preferences and privacy-respecting storage, no server log of location, no analytics by default. Optional CloudKit private sync in P2 only; keep fully functioning local-only use, explicit opt-in and conflict resolution.

Avoid excessive third-party packages, especially for foundational UI. Verify current API syntax in installed SDK and check each third-party license/security/privacy manifest. Implement a content provenance / source rights manifest in the repo. Do not embed a secret or personal key in code. Accessibility semantics are a feature requirement, not an optional polish task.

## 11. Onboarding, consent, and settings

First launch enters the **approved Home screen immediately**, without a mandatory setup or blocking permission sheet. In/after Home, show a non-blocking location choice: While Using, path toward Always (following Apple staged OS consent), or manually selected city; provide notification opt-in separately. Let the user deny/skip permissions and still read bundled offline Quran and adhkar. No splash screen or login gate. Settings include location/city, method/offsets, Iqama, notification categories, appearance, typography, reading preferences, Quran downloads, content credits and version, privacy and data export/reset. Avoid permissions prompts unless the related feature genuinely needs permission.

## 12. QA acceptance and release criteria

The FINAL accepted product behaviors and copy from `15_IMPLEMENTATION_UPDATE_EN.md`, `13_OWNER_APPROVED_DECISIONS_AR.md` and `config/` are REQUIRED acceptance criteria. Test selected reciter and adhan identities/rights, last-ayah/page/anchor restore, bookmark persistence, manual khatma confirmation/undo, local-day adhkar reset with history, two location authorization scopes, automatic travel refresh, performed-only prayer log and exact notification title/body rendering.

You MUST implement and document real tests for:

- Quran dataset integrity, all surah/ayah identifiers and mapping, checksum/provenance; no corrupted glyphs in RTL or missing verse markers.
- Adhkar authenticity/source references, repeat counter bounds, midnight/day rollover, progress persistence after relaunch, view-mode switching.
- Prayer-time unit tests with known Saudi reference cases and full metadata (source/date/location/timezone/method), midnight crossings, timezone switches, traveling and manual offsets.
- Qibla bearing pure geometry with independently verified sample reference and heading sensor permission/unavailability behavior on real hardware.
- Notification scheduling, deduplication, denied permission, time zone/location changes and custom-sound length constraints.
- Widget previews and actual device behavior; prior/after prayer boundary change, midnight, offline, App Group snapshot, lock screen variants, no endless high-frequency reloads.
- Hijri month lengths/week-start alignment, conversion/offset across year boundaries; Ramadan on/off seasonal states and fasting daily checklists.
- Nearby mosques with city search/no location, permission denied, no internet, no results, actual maps directions.
- Arabic RTL, Dynamic Type, VoiceOver, Voice Control where practical, contrast, reduced motion, light/dark, older and smaller iPhones, memory, launch and battery performance.
- Offline after clean first-run content preload, network outage, downloaded-audio absence, migration and recoverability.

Deliver an actual `xcodebuild` invocation or precise Xcode scheme instructions, test reports from commands YOU executed, and any device-only validation that remains to be done. Do not output ‘all tests pass’ unless they truly ran. Ensure App Store materials include: privacy policy URL requirement, disclosures for location permissions, accurately completed App Privacy details, licensed content credits, correct assets/screenshot requirements, age rating and accurate feature descriptions. Check current Apple App Review guidelines, not stale recollections.

## 13. Source truth / legal gates

Official Quran developer portal: https://qurancomplex.gov.sa/quran-dev/  
Apple App Review guidelines: https://developer.apple.com/app-store/review/guidelines/  
Widget refresh docs: https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date  
Dynamic widget dates: https://developer.apple.com/documentation/widgetkit/displaying-dynamic-dates  
Apple notification sound: https://developer.apple.com/documentation/usernotifications/unnotificationsound  
Islamic calendar: https://developer.apple.com/documentation/foundation/calendar/identifier-swift.enum/islamicummalqura  
MapKit search: https://developer.apple.com/documentation/mapkit/mklocalsearch

Verify terms, API behavior and version compatibility at the time of implementation; the links are entry points, not blanket permission to redistribute any content. Create `licenses/CONTENT_MANIFEST.csv` with columns: `id,kind,title,provider,source_url,edition,narration,version,license,attribution,redistribution_permission,verification_date,hash,reviewer,status,local_path`. Block public release if content rights or authoritative verification remain unresolved for a shipped module.

## 14. Required output artifacts and progress reporting

1. Real Xcode project/workspace source files with build instructions, separate widget extension and full Arabic strings.
2. `docs/IMPLEMENTATION_PLAN.md`, `docs/DESIGN_SYSTEM.md`, `docs/SCREENS_AND_FLOWS.md`, `docs/PROGRESS.md`, `docs/PRAYER_VALIDATION.md`, `docs/CONTENT_PROVENANCE.md`, `docs/APP_STORE_RELEASE.md`.
3. Automated unit/UI tests, offline and RTL previews, a clear sources/licenses record.
4. A final report distinguishing: **implemented**, **built**, **tested on simulator**, **tested on hardware**, **blocked by rights**, and **future work**.
5. Implement immediately in manageable vertical slices, showing relevant code changes and validation rather than stopping after planning. Respect the approved visual references above in every new screen and widget.

**Begin now:** inspect files and environment, create the implementation plan and source manifest, scaffold the native project, implement the design system and Arabic five-tab navigation, reproduce the approved Home layout, then proceed to the verified prayer engine and WidgetKit foundation. Continue through P1 as far as the available environment and verified source rights permit. Never use fabricated religious content or claim completion of unbuilt features.

## 15. Non-negotiable workflow checkpoint

For each feature, provide **source-of-truth, implemented files, test evidence, UI reference used, limitations and next dependency**. If a missing license, macOS/Xcode availability, signing team or an on-device sensor prevents complete verification, make that explicit, implement only safe portions and preserve the planned feature in the backlog. Follow `06_IMPLEMENTATION_MILESTONES_AR.md`. Start with a functioning five-tab Arabic SwiftUI shell, actual approved home components and WidgetKit model sharing rather than replacing the design with a web wrapper.


## Owner-finalized visual delivery pack — mandatory

The owner selected icon **C LIGHT**, not the previous provisional icon A. Consume `10_VISUAL_BUILD_MAP_AR.md` and `11_ASSETS_USAGE_EN.md` before writing UI. The `ui-references/` images and `references/` photos are visual aids only, not literal content. The `ready-for-xcode/Assets.xcassets/AppIcon.appiconset/` directory is a deliverable to copy into the actual target assets (merge directories safely rather than overwriting the project's other assets). Start with buildable iPhone navigation, approved Home layout, Quran/Adhkar styles, Prayer/Qibla style, and WidgetKit. Add Hijri, Ramadan and Mosque feature slices with correct no-data states. Remember that illustrative times, historic placeholders, fake phone screenshots, and model-generated religious text must NEVER appear as authoritative live app data.


## 16. FINAL OVERRIDE — OWNER APPROVED 2026-10-26
Read `13_OWNER_APPROVED_DECISIONS_AR.md`, `14_APPROVED_NOTIFICATIONS_AR.md`, `15_IMPLEMENTATION_UPDATE_EN.md`, `config/WAQAR_APPROVED_DECISIONS.json` and `config/WAQAR_NOTIFICATION_COPY_AR.json`. These files take precedence over any generic/superseded variants above. Preserve all visual assets exactly. Implement real logic and exact notifications, do not ship unsourced audios.
