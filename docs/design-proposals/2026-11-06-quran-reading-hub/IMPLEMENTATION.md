# Quran reading dashboard — approved 6 November 2026

## Scope: reading hub only
The owner requested a redesign of the **«القراءة» tab inside the Quran hub**, *not* the full-page Mushaf reader (image four of the user's screenshots), nor the recitations player.

Source: `progressive/phase-08/WaqarXcodeStarter/App/Screens/QuranScreen.swift`.

## New visual structure (top to bottom)
1. Pale Quran header, title «القرآن الكريم», subtitle and Hafs badge.
2. One segmented switch: **القراءة** / **التلاوات**. Selecting recitations changes the content in place to the pre-existing `QuranListeningHome`.
3. Compact forest-green **متابعة القراءة** card: real surah, last ayah/page/juz, clear resume button and **confirmed-only** khatma progress. The book ornament is decorative, with no fictitious Quran text.
4. Two rows of **four Quran-only shortcuts**: فهرس السور, البحث, العلامات المرجعية, الختمة. At accessibility text sizes they form one column.
5. Existing functional bookmarks and khatma confirmation controls, preserved on the page.
6. **آية اليوم**, sourced from the bundled verified Mushaf and rotating on the same prayer-location day as the Home/widget. Tapping the whole card opens the exact displayed ayah.

## Must NOT appear in this tab
- Prayer times, sunrise times, next adhan, prayer progress arcs, sun/mosque prayer-path graphics and prayers-performed state.
- A second «التلاوات» card or duplicated reciter strip under the reading content.
- A recitations/rights disclaimer inside the Quran reading screen (D37 keeps licences under Sources).

D27's earlier «الساحة مع المواقيت» is superseded **for the Quran reading hub only**. It does not affect PrayerScreen or the app's Home screen. D41's single reading/listening selector stays.

## Function contract
- Resume uses saved `WaqarQuranReadingPosition`; no guessed page when missing (start from page 1).
- Fهرس/بحث work on the existing verified Quran source and are disabled when the corpus is unavailable.
- Bookmarks are shown from the existing saved user data and open their original positions.
- Khatma counts **only explicit confirms**; a confirmation dialog and undo remain available, even after moving the old action off the prayer arch.
- Ayah text comes exclusively from `WaqarQuranLibrary`, and links use the exact `QuranRoute.reader(page:focus:)` with that verse key.
- Recitations remain in the existing upper tab. A compact player bar may remain visible *only while playback is actually active*; it is not a second recitations index.
- `QuranReaderView.swift` and all WidgetKit layouts remain untouched.

## Verification status
This change is **source-only**. The owner explicitly requested **no Build**, so no Swift compile, iOS Simulator, screenshots, TestFlight, merge or runtime tests were performed. UI test source in `WaqarUITests.swift` was updated and extended, but **not run**.

### Future (only if the owner authorizes it)
- Review SwiftUI compile and RTL, Dynamic Type and VoiceOver behaviour.
- Confirm mode switching, exact resume, bookmark and khatma persistence, one recitations tab and exact daily-verse navigation.
- Compare a real simulator screenshot to the approved visual, then review possible conflicts with recitations PR #33, which edits `QuranScreen.swift` independently.
