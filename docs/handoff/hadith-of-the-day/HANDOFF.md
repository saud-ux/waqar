# Hadith of the day («حديث اليوم»): handoff for a new Claude session

You continue the app **وقار / WAQAR** (iPhone SwiftUI + Android Kotlin/Compose). Everything needed is in this repository; start from branch
`claude/keen-mayer-psug16` (it equals or is ahead of `main`) and work on a new branch of your own. Read `docs/DECISIONS.md` from row D260 on (D266 names,
D260/D269/D270/D286/D287 widgets, D278 panel, D281-D284 texts from the IslamHouse sites).

## The owner
- Not a programmer; reads on an iPhone; writes Saudi Arabic. **Answer, and write every text in the app, in simple short Modern Standard Arabic.** Show pictures.
  Ask one clear question at a time. When you need approval, end with the question in its own paragraph.
- Show every design in an artifact that can be tried by hand, not as pictures («ورني التصاميم دايما بارتفاكت», 2026-12-31). A video only when asked.
- Never: pull requests, App Store review submission, paid tools. **No push to `main`, no Supabase change, no upload anywhere, no GitHub Actions run without a yes each time.**
  The repository is private and macOS minutes are paid (about 2.5 USD for a full iPhone check): test everything here first, then ask once.
- Never publish the owner's email or phone, never ask for secrets in chat, no model names in commits or code.

## Rules for religious text (binding)
1. Order of references (D283): what the Saudi government publishes; then Ibn Baz and Ibn Uthaymin; then the IslamHouse sites. The owner's words:
   «المملكة العربية السعودية وما تنشره الحكومة، وعن ابن باز وابن عثيمين».
2. Hadith text, grade, attribution, explanation and benefits are copied letter for letter from HadeethEnc.com. **Nothing is written, translated, corrected, shortened
   or paraphrased by you.** A hadith is never cut with «…»: where it does not fit, show its topic and «اقرأ», not a part of it.
3. Written permission from the IslamHouse team exists (2026-12-29). Conditions: text as published; «المصدر: HadeethEnc.com» where the text appears; free for all;
   refresh to the latest version before each release; report errors to them.
4. The hadith's face is Amiri (already in the app), so that it is never mistaken for the Quran.

## What was studied
API: `https://hadeethenc.com/api/v1/` : `languages`, `categories/list/?language=ar`, `hadeeths/list/?language=ar&category_id=C&page=P&per_page=200`,
`hadeeths/one/?language=L&id=N`. Be gentle (4 requests at once, cache). The site and `hadeethenc.com` must be in the environment's allowed hosts.
- 3574 hadiths in Arabic; 2464 are sahih and in al-Bukhari or Muslim.
- `candidates.json` here: **349** of them on virtues, manners, dua and exhortation (categories 265-269), one quotation of at most 200 letters. 178 name a commentary by
  Ibn Uthaymin among their references: prefer these.
- Translations among the 349: hi 275, en 276, id 274, fa 272, tr 269, ru 269, ur 267, bn 255, es 254, fr 184, de 117.

## Still to do for the selection
- A Hijri year has 354 or 355 days. Remove duplicates (for example 4717 and 66520 are the same) and hadiths that cannot be understood alone (for example «نعم»), or that suit a
  specific question rather than a daily card; about 300 will remain. Fill up from the other sahih hadiths of both books (categories 121 worship, 59-65 belief). Give the owner a short list to look through.
- Hadiths tied to days: Friday, Ramadan, the last ten nights, Arafah, Ashura, the ten days of Dhul-Hijjah: shown on those days, from the same source only.
- One file per language, like the names (`docs/enc-tools/CONTRACT.md` has the format rules, `docs/enc-tools/assemble.py` builds the index): Arabic bundled in the app, other languages downloaded
  from the R2 folder `enc/hadith/` (upload only after a yes). No file for a day in a language: show the Arabic with nothing beside it.

## The design (follows «اسم اليوم» and «آية اليوم», asked by the owner)
Pictures in `designs/` (made by `g.py`, `g2.py`; they are mock-ups, not app code):
- **Page** like the name of the day: a full photo (WAQAR's own names/share photos, calm ones, dark veil so the text reads), the strip «الكل» + topics, date line, narrator line, the hadith in
  the middle, «متفق عليه · صحيح», then dark cards: «الشرح», «من فوائد الحديث», «المصدر» with a link.
- **Share** like the name's card: «الحديث» or «الحديث والشرح», «الخط والشعار», drag to move, save, share.
- **Home**: a card in «يومك» under «آية اليوم», same layout and pills («مشاركة», «اقرأ الشرح»), photo ground.
- **Widgets** small, medium, large: the gold frame on ivory of «آية اليوم», or the photo of «اسم اليوم»; also editable in «الويدجت» (looks, «سماء الوقت», parts).
- **Reminder**: optional, off at first, the person's own time, like the name's reminder.
- **Panel**: a switch to show or hide it (like `names_of_allah`), hidden in store builds until the owner turns it on.

### Waiting for the owner (ask first)
1. Is the design approved? 2. Which widget look is the default: the ivory frame (recommended: long text reads better) or the photo? The owner saved two pictures for themself:
`designs/owner-saved-page.png` (the lighter veil) and `designs/owner-saved-widget.png` (the photo look): a hint, not yet a decision.

## Where to copy from
- iPhone: `progressive/phase-08/WaqarPresentationCore/Sources/WaqarPresentationCore/WaqarNamesOfAllah.swift`, `WaqarPanelNames.swift`; in `WaqarXcodeStarter`: `App/Screens/Names/*`, `App/Services/WaqarNames.swift`,
  `WaqarNameWidgetPublisher.swift`, `WaqarEncStore.swift`, `Widgets/WaqarNameWidget.swift`, `Widgets/WaqarWidgets.swift`, `App/Shared/WaqarWidgetStyle.swift`, the verse card in `App/Screens/HomeScreen.swift`.
- Android: `core/.../NamesOfAllah.kt`, `WidgetCatalog.kt`, `Enc.kt`; `app/.../ui/names/NamesScreens.kt`, `widget/NameOfDay.kt`, `widget/WidgetDrawings.kt`, `StyledDrawings.kt`, `data/EncStore.kt`, tests `NamesTest.kt`, `StyledWidgetsTest.kt`.
- Interface words: Arabic is the key; add each new one to the 10 language files + English on both platforms (`android/tools/words.py`, `progressive/phase-08/tools/build_language_strings.py`).

## Checks
`python3 scripts/check_repo_hygiene.py` (15/15), `python3 scripts/check_release_config.py` (507/507), `python3 progressive/phase-08/tools/validate_phase_08.py`,
`swift test` in `WaqarWords` and `WaqarPresentationCore` (needs a Swift toolchain for Linux from download.swift.org), Android `:core:test` and `:app:testDebugUnitTest`
(needs the Android SDK 36 and Java 21; run the app tests in groups, a full run is long). Two old Android failures are known: `ShareTest.savingWritesAJpegToThePhotos`,
`LockScreenTest.withTheBackgroundAFixWhileTravellingMovesTheCity`. There is no Xcode on Linux: put logic in the packages with tests, and read every app file twice.

## Numbers
In TestFlight: 1.0.6 (53.2). Next version 1.0.7. Next Android test file 25. Next decision row D288.
