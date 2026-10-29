# WAQAR — PHASE 07 REPORT

## A. Status

**PASS** (2026-10-29): merged with Phases 06 and 08 in PR #6 (`3b354c4`, owner decision D12); macOS CI green on the PR (run 40853261574). The first macOS run found one UI-test mismatch, fixed in `4319fe5` (an out-of-range Quran page link opens the Quran tab).

Earlier status: ENGINEERING IMPLEMENTED — CI PENDING (`MACOS CI PENDING — ACTIONS QUOTA EXHAUSTED`).

- The owner authorized Phase 07 engineering while Phase 06 validation is pending.
- Nothing here is compiled or tested on macOS yet, and Phase 06 is **not** PASS.
- No PR is open, no workflow ran, and nothing was merged.

## B. Branches (stacked)

```
main (fcf9cd6, Phase 05 merged)
 └─ phase-06 (70d81a2, Phase 06 engineering, CI pending, no PR)
     └─ phase-07 (this phase, branched from 70d81a2)
```

- **Why stacked:** Phase 07 needs Phase 06's prayer days, the place's time zone and the session model, so it branches
  from the saved `phase-06`, not from `main`.
- **Pushes:** `phase-07` is pushed only. `ios-ci.yml` runs on PRs into `main` and pushes to `main`, so a push to
  `phase-07` starts nothing (verified with the API: 0 runs).
- **Later integration (no history rewrite, no force-push):**
  1. Fix and merge `phase-06` through its own PR (#6) once CI runs.
  2. Merge `main` (now containing Phase 06) **into** `phase-07` with a normal merge commit, resolve any conflicts, and
     re-run local checks.
  3. Before opening the Phase 07 PR: `git diff main...phase-07 --stat` must show only Phase 07 files (widgets, shared
     data, router, tests, docs). If Phase 06 fixes changed shared files, review them in that merge commit.

## C. What existed vs. what Phase 07 added

| Area | Before | Phase 07 |
|---|---|---|
| Configurations | 10 registered (kinds and families correct) | **Kept unchanged** (kinds, families, bundle order), with Arabic descriptions per widget |
| Timeline | 1 entry, refresh every 15 min, so the next prayer went stale after it passed | An entry at **each prayer time**, 30 min before each (relevance), and local midnight; refresh at most every 6 h; the app reloads only when content changes |
| Times | Formatted in the **device** zone | Formatted in the **prayer location's** zone (`WaqarArabic.time`); none shown without a zone |
| Data | v1 snapshot: next prayer, today's 5 times, page, khatma, adhkar counters | Schema 2 (same key, optional fields): computed days with sunrise, zone, today's performed prayers, surah and ayah, adhkar gate. v1 data still decodes |
| Adhkar | Always-zero counters | Honest "بانتظار الاعتماد" gate (0 texts released) |
| Qibla | Text shortcut | Shortcut only: no compass and no direction drawn; opens the Prayer section |
| Deep links | Tab switch only | Validated routes, including `quran/resume` (saved verse) and `quran/page/N`; malformed links never guess a page |
| Gallery | Nothing | Labelled "معاينة" sample, only when no real data exists; `#Preview` for all ten (DEBUG) |

## D. The ten widgets

| # | Widget | Family | Shows (real data only) | Empty state | Opens |
|---|---|---|---|---|---|
| 1 | الصلاة القادمة | small | next obligatory prayer, its time (place zone), system countdown, city | "المواقيت غير محدّثة" + open WAQAR | Prayer |
| 2 | متابعة القرآن | small | surah, ayah, page, khatma bar | "لم تبدأ القراءة بعد" | reader at the saved verse |
| 3 | أذكار اليوم | small | adhkar gate (counters only after release) | "بانتظار الاعتماد" | Adhkar |
| 4 | القبلة | small | shortcut | — | Prayer (qibla) |
| 5 | مواقيت الصلاة | medium | Fajr, **Sunrise** (marker), Dhuhr, Asr, Maghrib, Isha; next highlighted; countdown | update prompt | Prayer |
| 6 | ورد اليوم | medium | resume page and surah, khatma; adhkar gate | prompts | reader |
| 7 | ملخص اليوم | large | next prayer and countdown; today's five with **أُدّيت** marks and count; Quran and khatma; adhkar gate | update prompt | Prayer |
| 8 | الصلاة — شاشة القفل | accessoryRectangular | next prayer, time, countdown (accentable) | prompt | Prayer |
| 9 | القرآن — شاشة القفل | accessoryCircular | khatma gauge with the current page | book symbol | reader |
| 10 | القبلة — شاشة القفل | accessoryInline | "القبلة في وقار" | — | Prayer (qibla) |

- **Visuals:**
  - approved forest/sage/ivory/sand palette; RTL forced in the view; Arabic-Indic digits;
  - text scales down before truncating;
  - Lock Screen families use system accessory rendering (clear container background, `AccessoryWidgetBackground` for
    the empty circular state); no forced colours.

## E. App Group and shared state

- **Configured:**
  - group `group.com.saudux.waqar` in both entitlements files and in `WaqarWidgetStorage.appGroup`;
  - snapshot key `waqar.widget.snapshot.v1`, unchanged.
- **Not yet done (owner action, Phase 08):**
  - register the App Group and the widget App ID (`com.saudux.waqar.widgets`) with Apple;
  - sign both targets.
- **Simulator caveat:** unsigned Simulator builds may not share the group container between app and extension, so
  widgets can show their honest empty state there. Real sharing needs signed builds on a device.
- **Writer:** the session writes from computed data only, and reloads timelines only when the content changed (prayer
  boundary, city change, tracker, khatma, reading position).

## F. Tests (written; **NOT RUN**: no Swift toolchain, Actions quota exhausted)

| Suite | New | Covers |
|---|---|---|
| WaqarPresentationCore `WidgetDataTests` | 12 | Deep-link routes and 16 hostile or malformed URLs; v1 snapshot decode; shared-store round trip; sanitising; next prayer across midnight and staleness; today in the place's zone; performed only on its day; entry dates (prayers, 30 min before, midnight, cap); relevance; formatting in Riyadh vs Tokyo with Arabic-Indic digits; labelled sample |
| iOS `WidgetSnapshotOnDeviceTests` | 4 | Builder on Simulator: sorted days, sunrise, next prayer, prayer-order performed list, place zone, surah only with a position, nothing invented without data, reload only on change, shared-defaults round trip |
| UI `testWidgetDeepLinksOpenReaderPagesAndRejectMalformedRoutes` | 1 | Opens reader page ٥٠ by link; page 9999 not guessed (opens the Quran tab, reader closed); unknown host opens Home; qibla opens Prayer |

**Totals and CI gates:** package **220**, iOS **45 unit + 19 UI = 64**; the CI minimums are raised to match.

**Limits of automated testing:**
- Rendering inside the Home Screen and Lock Screen can't be driven by XCUITest. Widget appearance needs Xcode
  previews or a device check (section H).
- Snapshot-image tests were not added because they aren't reliable across Simulator versions.

**Local checks (all PASS):**
- hygiene 15/15; preflights 36/36 and 32/32; adhkar, Quran DB and importer checks;
- Phase 08 validator: 10 widget configurations, all six families, system countdown style, approved iqama copy. Its
  `swiftc` parse step is **NOT RUN** (no toolchain);
- shell syntax; bracket balance of the 12 changed Swift files.

## G. Preserved

- **Content:** Quran DB, font and licence (pinned, verified); the 38 protected files; the notification copy.
- **Data:** the widget snapshot key is unchanged; no store schema change.
- **Product:** the five tabs; the ten widget kinds; the Phase 06 code, extended only by the widget writer and the router.

## H. Remaining work and owner actions

1. **macOS CI:** after the quota resets, first PR #6 (Phase 06), then the Phase 07 PR as described in section B.
2. **Apple setup (Phase 08):** register the App Group and widget App ID, and provide signing.
3. **Device check:**
   - add each of the ten widgets;
   - check Arabic layout, truncation and contrast;
   - check the countdown rollover at a prayer time, the midnight change, and that a widget link opens the right screen.
4. **Not started:** Phase 08.
