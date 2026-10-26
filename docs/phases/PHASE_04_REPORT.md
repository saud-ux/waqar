# WAQAR — PHASE 04 REPORT

Status: PASS
Branch: `phase-04` (from `main@cfd783d`, the PR #3 merge, verified) → PR into `main` (not merged; the owner merges)
Pull Request: https://github.com/saud-ux/waqar/pull/4
CI evidence (authoritative): https://github.com/saud-ux/waqar/actions/runs/40380821966, commit `6551706`, success
First Phase 04 run (found 3 UI-test issues + 2 visual bugs, all fixed): https://github.com/saud-ux/waqar/actions/runs/40378715548, commit `dd6843d`
Baseline before Phase 04 (`main` after the PR #3 merge): https://github.com/saud-ux/waqar/actions/runs/40376348471, success (156 package / 14 iOS tests)
Date: 2026-10-26

## Commits
| Commit | Summary |
|---|---|
| `70e2c81` | Khatma undo + per-day prayer count (WaqarLocalStateCore); `WaqarArabic` digits, percent, noun agreement and locale (WaqarPresentationCore); package tests |
| `dd6843d` | The five screens, components, session wiring, widget digits, accessibility, 2 iOS unit + 4 UI tests, CI count gates + screenshot export |
| `6551706` | Fixes found by run 1: invisible confirm-button label, header overflow at the largest text size, bidi marks in accessibility labels and tests |
| (docs commit, `[skip ci]`) | README, KNOWN_ISSUES, RELEASE_GATE_MATRIX, PHASE_STATUS, this report, 10 real screenshots |

## Files changed (source)
- `progressive/phase-02/Sources/WaqarLocalStateCore/{WaqarDailyState.swift, WaqarLocalStateStore.swift}`, `Tests/.../WaqarLocalStateTests.swift`
- `progressive/phase-08/WaqarPresentationCore/Sources/WaqarPresentationCore/WaqarArabicFormatting.swift` (new), `Tests/.../PresentationTests.swift`
- `progressive/phase-08/WaqarXcodeStarter/App/Components/{WaqarTheme.swift, WaqarSkyline.swift, WaqarPrayerViews.swift (new)}`
- `progressive/phase-08/WaqarXcodeStarter/App/Screens/{HomeScreen, QuranScreen, AdhkarScreen, PrayerScreen, MoreScreen}.swift`
- `progressive/phase-08/WaqarXcodeStarter/App/{WaqarApp.swift, Services/WaqarSession.swift}`, `Widgets/WaqarWidgets.swift`
- `progressive/phase-08/WaqarXcodeStarter/{AppTests/LocalStateOnDeviceTests.swift, AppUITests/WaqarUITests.swift}`
- `.github/workflows/ios-ci.yml`

No protected file, approved notification text, config, reciter or adhan choice was changed.

## C. Screen-by-screen

| Screen | Work done | Still gated or pending |
|---|---|---|
| **Home** | Approved order: skyline header (city, Umm al-Qura date, settings button → More) → next-prayer card overlapping the header (name, countdown, **entry time**, mosque motif) → **6-entry strip incl. Sunrise** with the next prayer highlighted and performed prayers checked → 4 shortcuts ("مواقيت الصلاة" per spec) → continue reading from the saved position → adhkar card (gated) + **khatma progress ring** (confirmed pages only) → gated verse of the day. **Bug fixed:** the Qibla shortcut opened More; it now opens the Prayer section, consistent with `waqar://qibla` | Real times need location (P06). Verse and adhkar content are P05 |
| **Quran** | Scenic header; official-text gate kept; saved-position line; **bookmarks list with delete** (real store); khatma ring, page stepper, status (مؤكدة / غير مؤكدة), **confirm and undo** with confirmation dialogs; nothing counts while scrolling | No reader, so position and bookmarks cannot yet be created (P05, needs the KFGQPC text) |
| **Adhkar** | Approved chip row (6 categories, selected state uses both a border and bold text, not colour alone); per-category "بانتظار الاعتماد" card; Hisn al-Muslim review notice | **No texts, counts or counters** until review and rights (P05). The counter + daily history model exists and is tested |
| **Prayer** | City and date card; next-prayer card; six-row times list; **"أُدّيت" buttons with an accessible label, selected trait and value** (previously the toggle label was hidden from VoiceOver); "أُدّيت اليوم: n من ٥" summary; qibla gate | Times, manual city (D10), iqama and notifications: P06 |
| **More** | Location and notification settings that exist today; feature index: Hijri calendar (today's real Umm al-Qura date), Ramadan, nearby mosques, each marked **قريبًا**; privacy statement; app version in Arabic-Indic digits | Notification permission persistence (F1/F2): P06 |

All five tabs keep the approved order (الرئيسية، القرآن، الأذكار، الصلاة، المزيد). Home opens first, with no onboarding. Deep links are unchanged.

**Visual fidelity:**
- **Palette:** follows the approved forest/sage/ivory/sand color reference. The procedural skyline moved from teal-blue to the palette, because the color reference outranks the bluish layout mockups (10_VISUAL_BUILD_MAP §priorities).
- **Deliberate, documented differences:**
  - The header is a rounded inset card rather than a full-bleed photo.
  - There is no photographic Quran or landscape art; no licensed assets exist, so none were invented.

## D. Persistence
| Data | Behaviour | Evidence |
|---|---|---|
| Khatma | Confirm only by explicit action; reconfirming is a no-op; **undo** (`undoKhatmaPage`) is idempotent and rejects unconfirmed or out-of-range pages; never exceeds 604; never touches the reading position or bookmarks | package tests + iOS unit test + **UI relaunch test** |
| Prayer tracker | "Performed" only; per local day (Riyadh midnight tested); no double counting; undo by tapping again | package test + **UI relaunch test** |
| Reading position / bookmarks | Shown from the store; bookmark delete wired | existing package tests (save/restore, multiple bookmarks, reopen) |
| Adhkar progress | Daily reset with history kept (existing model); not surfaced in the UI without approved content | existing package tests |
| Schema | **Unchanged (v2)**: undo removes from the existing set; existing files load as before; corrupt-file quarantine unchanged | existing migration/quarantine tests |

Persistence runs on the store actor off the main thread; the UI refreshes from snapshots after each write.

## E. UI/UX: RTL, Arabic and accessibility
- **Arabic digits (D6):** an app-wide `ar_SA@numbers=arab` locale plus `WaqarArabic`. Times, counts, pages, percentages and the Hijri date use Arabic-Indic digits, as do the widgets' visible numbers. Number-noun agreement is handled (صفحة واحدة / صفحتان / ٣ صفحات / ٦٠٤ صفحات / ١١ صفحة). Identifiers, keys and URLs are untouched. **Notification bodies are unchanged and still use Western digits; that formatting is Phase 06.**
- **Dynamic Type:**
  - No fixed font sizes or fixed text heights.
  - At accessibility sizes the strip becomes a 2-column grid, the shortcuts become 2 columns, and the progress cards stack.
  - The header grows with its text; the location sheet adds a `.large` detent.
  - Verified with the **AccessibilityXXXL** UI test and screenshots 07–09.
- **VoiceOver:**
  - Icon-only buttons are labelled ("الإعدادات والمزيد", bookmark delete); decorative art is hidden; titles carry the header trait.
  - Strip cells read name, time and state ("الصلاة القادمة", "أُدّيت").
  - Performed buttons expose a label, value and hint, plus the selected trait.
  - The khatma ring exposes its percentage as a value.
- **Other interaction rules:** 44 pt minimum targets; state is shown as text or a check mark, never colour alone; there are no animations, so Reduce Motion needs no special handling.
- **Orientation:** unchanged, as instructed. **Owner decision pending** (KNOWN_ISSUES X15).

## F. Tests (run 40380821966, Xcode 26.6, iPhone 17 Pro / iOS 26.5)
| Suite | Result | Change vs P03 |
|---|---|---|
| Swift packages (7/7) | ✅ **163/163**: phase-02 17, 03 28, 04 15, 05 6, 06 43, 07 37, presentation 17 | +7 (khatma undo ×2 contexts, range limit, per-day count; digits, percent, nouns, time digits) |
| `WaqarTests` (iOS unit) | ✅ **12/12** | +2 (khatma undo on device, Arabic time digits on device) |
| `WaqarUITests` (real app) | ✅ **8/8** | +4: shortcuts and settings navigation; **prayer tracker survives terminate + relaunch** (then undone); **khatma confirm survives relaunch, then undo**; AccessibilityXXXL reachability. Adhkar check strengthened to all 6 chips gated |
| Debug simulator build + tests | ✅ TEST SUCCEEDED | |
| Unsigned Release build (generic iOS) | ✅ BUILD SUCCEEDED | |
| Compiler warnings in WAQAR sources | ✅ 0 | |
| Static job (Linux) | ✅ hygiene 12/12, preflights, `validate_phase_08.py` | |

**CI hardening (no weakening):**
- `PACKAGE_TESTS_MIN=163` and `IOS_TESTS_MIN=20`: a smaller executed count fails the run.
- The xcresult must be "Passed" with 0 failed and 0 skipped.
- Screenshots are exported from the xcresult and uploaded (`if-no-files-found: error`).

**Run 1 (40378715548) failures and how they were resolved:**
1. **3 UI tests:** SwiftUI wraps interpolated values in Unicode bidi-isolation marks.
   - The tests now normalise those marks before comparing labels.
   - The app's programmatic accessibility labels are now plain strings.
2. **Visual bug, Quran:** the confirm button's label was dark on dark green, because a card style overrode it. It is now explicitly white.
3. **Visual bug, Home at the largest text size:** the header overflowed. It now grows with its content.

All other 17 tests, the builds and the packages passed in run 1.

## G. Simulator evidence (real screenshots, not mockups)
Ten screenshots captured by the UI tests in run 40380821966 are stored in `docs/phases/phase-04-screenshots/`. The CI artifact `simulator-screenshots` expires 2026-11-02.

| File | Content |
|---|---|
| `00-location-choice.png` | First-launch location sheet over Home |
| `01-home.png` | Home (no location: honest "—" times, gated cards) |
| `02-quran.png`, `06-quran-khatma-confirmed.png` | Quran gate, resume, bookmarks, khatma (0 → 1 confirmed page) |
| `03-adhkar.png` | Category chips + pending-approval card |
| `04-prayer.png` | Prayer: location card, next-prayer card, times list with "أُدّيت" |
| `05-more.png` | Settings + feature index |
| `07`–`09` …`-accessibility-xxxl.png` | Home, Quran, Prayer at the largest accessibility size |

**Review against the references:**
- **Matches:** RTL, palette, card language and Home order, with Arabic-Indic digits throughout.
- **Found and fixed:** the two run-1 visual bugs.
- **Remaining note:** F19 (the ring shows "٠٪" for 1/604 pages). No personal location appears in any screenshot; the simulator has none.

## H. Assets and security
- **Protected assets:** SHA-256 **PASS** for all 38, on disk and in the git index (local and CI).
- **Notifications:** the 10 templates are **EXACT** (static gate + runtime iOS test against the protected config).
- **Brand icon:** **UNCHANGED**.
- **Secrets and costs:** no secrets, no new dependencies, analytics or networking. CI still uses no Apple secrets.
- **Credentials:** GCM only.
- **macOS runtime this phase:** 2 runs of about 14.5 min each. The docs commit uses `[skip ci]`.

## I. Remaining issues
| Severity | Issue | Area | Target |
|---|---|---|---|
| High (release) | Widget App ID + App Group registration; privacy manifest | Apple | P07/P08, before P10 |
| Medium | Notification permission not remembered (F1); adhan default (F2); notification digits (F6 remainder) | Notifications | P06 |
| Medium | Manual city (KSA + GCC + international, offline search) (F3/D10); iqama UI (F5); official timetable comparison (F13) | Prayer | P06 |
| Medium | Quran reader, adhkar texts/counters, audio (gated) | Content | P05 |
| Low | Orientation policy (X15) | Info.plist | **Owner decision** |
| Low | Hijri date has no user offset (F17) | Calendar | later |
| Low | Ring percent rounding (F19) | Quran/Home | polish |
| Low | Full VoiceOver audit on a physical device | Accessibility | P10/P12 |

## J. Phase 05 readiness
**Ready.**
- The UI already has honest slots for the Quran reader, the adhkar texts and counters, and audio.
- The importer and rights gates exist from earlier packages.
- CI enforces test counts, so new content tests will be counted.

## K. Owner actions
1. Review and merge PR #4 (Claude Code never merges).
2. Decide the orientation policy: portrait only (matching the approved designs), or keep portrait + landscape.
3. Approve Phase 05 when ready.

Phase 05 will also need the actual official Quran dataset and permissions (KFGQPC), plus a reviewer for the adhkar texts.
