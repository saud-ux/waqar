# WAQAR — Owner decisions log

Precedence when sources conflict: **latest direct owner approval > `config/WAQAR_APPROVED_DECISIONS.json` > approved decision documents (`13_OWNER_APPROVED_DECISIONS_AR.md`, `01_PRODUCT_SPEC_AR.md`, `14_APPROVED_NOTIFICATIONS_AR.md`) > older generic prompts.**

The protected files (`config/`, `13_*`, `14_*`) are not edited to record new decisions. New owner decisions are logged here. A protected file changes only when the owner explicitly approves that specific edit.

## Standing product contract (from approved documents)

- Native SwiftUI iPhone app, Arabic-only, RTL, iOS 17+. No React Native, Flutter or web wrapper.
- C Light icon; forest/sage/ivory/sand palette; approved Home composition; 5 tabs: الرئيسية، القرآن، الأذكار، الصلاة، المزيد.
- 10 widget configurations: 4 small, 2 medium, 1 large, 3 Lock Screen.
- 10 notification templates used verbatim (`config/WAQAR_NOTIFICATION_COPY_AR.json`).
- Reciters: ياسر الدوسري، عمر بن ضياء، هزاع البلوشي، ماهر المعيقلي، عبدالله البعيجان. Adhan voices: ناصر القطامي، ياسر الدوسري.
- Home opens first; location choice is non-blocking; iOS staged authorization is honored; prayer tracker records "performed" only; khatma pages count only after explicit confirmation (and can be undone).
- Free; no ads, subscriptions, required login or unnecessary backend.
- Qur'an, adhkar and audio ship only from verified sources with documented rights.

## Decisions recorded during this delivery plan

| ID | Date | Decision | Source | Applies in |
|---|---|---|---|---|
| D1 | 2026-10-26 | Widget extension bundle ID **`com.saudux.waqar.widgets`** (register with Apple before signing) | owner, Phase 00 | P02, P07, P08 |
| D2 | 2026-10-26 | App Group **`group.com.saudux.waqar`** (register before use) | owner, Phase 00 | P07 |
| D3 | 2026-10-26 | GitHub plan is **Free**, so keep macOS CI minimal: manual dispatch, path filters, concurrency cancel, no paid services | owner, Phase 00/01 | P02–P11 |
| D4 | 2026-10-26 | Initial commit `16af64f` was pushed by the owner and is kept as history | owner, Phase 00 | P01 |
| D5 | 2026-10-26 | Unknown-city fallback bodies approved verbatim: adhan `دخل وقت صلاة {prayer_name}. تقبّل الله طاعتك.`; iftar `دخل وقت المغرب. تقبّل الله صيامك.` | owner, Phase 00 | P06 |
| D6 | 2026-10-26 | **Arabic-Indic digits (١٢٣)** in notifications and UI (ar-SA formatting) | owner, Phase 00 | P04, P06 |
| D7 | 2026-10-26 | Each phase lands as **one branch + PR into `main`**; the owner merges; never force-push or auto-merge | owner, Phase 00/01 | P01+ |
| D8 | 2026-10-26 | First beta is **light-mode only**; dark mode needs a separate design approval | owner, Phase 00 | P04 |
| D9 | 2026-10-26 | **Honest gated beta** accepted: Qur'an, adhkar and audio stay "pending approval" until cleared | owner, Phase 00 | P05, P10 |
| D10 | 2026-10-26 | **City selection (supersedes the Phase 00 "Saudi-only" wording):** see below | owner, Phase 01 | P06 |
| D11 | 2026-10-26 | Git authentication uses **Git Credential Manager only**; the plaintext `~/.git-credentials` was removed after GCM-only auth was verified. The owner rotates the token after the Phase 01 PR opens | owner, Phase 01 | P01 |
| D12 | 2026-10-29 | Phases 06–08 land together as **one PR from `phase-08` into `main`** (exception to D7's one PR per phase). The three phases are stacked and were tested together on macOS ([run 40848348645](https://github.com/saud-ux/waqar/actions/runs/40848348645)); one PR run fits the Actions budget. The owner asked Claude to open and merge it once its CI is green | owner, 2026-10-29 | P06–P08 |
| D13 | 2026-10-31 | The app stays **portrait only**, even when the iPhone is rotated (`UIRequiresFullScreen` set). The approved designs are portrait | owner, 2026-10-31 | P09 |
| D14 | 2026-11-02 | **New Home design «أُفق»**, light aqua-green tone, replaces the previous Home composition. Other tabs keep the forest/sage/ivory/sand palette until their own redesign is approved. Mockup and notes: [`docs/design-proposals/2026-11-02/`](design-proposals/2026-11-02/README_AR.md) | owner, 2026-11-02 | Home |
| D15 | 2026-11-02 | **«خط ثمانية» (thmanyah Sans) for Home numbers**: countdown, the six day times and the khatma percentage. The owner then picked **Bold with Western digits (123)** from the [previews](design-proposals/2026-11-02/numbers/README_AR.md); this exception to D6 covers these Home numbers only, everything else keeps Arabic-Indic digits. Its [license](https://font.thmanyah.com/licenses) allows embedding in a mobile app but forbids uploading, hosting or redistributing the files, so **the font files are never committed, pushed, uploaded or attached anywhere** (GitHub included); `App/Resources/Fonts/` and `*.otf` are git-ignored, and builds without them fall back to the system font. Rendered PNG previews may be committed. Getting the files into the signed build waits for an official direct link or Thmanyah's written OK | owner, 2026-11-02 | Home, P09 |
| D16 | 2026-11-02 | **Adhkar approved from [hisnmuslim.com](https://hisnmuslim.com)** (Hisn al-Muslim, Saʿīd al-Qaḥṭānī). The owner is the approver of record (`review.reviewer`), on 2026-11-02. The 19 existing categories (plus «الذهاب إلى المسجد») are imported from a checksummed API snapshot by `progressive/phase-04/tools/import_hisnmuslim.py`: text and repetition counts exactly as published, Quran passages matched to whole official verses and shown from the KFGQPC text. The site offers a public developer API but states no written licence; keep the app free, or obtain written permission before any commercial use. No word-by-word scholarly proofreading is recorded | owner, 2026-11-02 | Adhkar |
| D17 | 2026-11-02 | **Quran reader design «أ» (صفحة المصحف)**: cream paper, gold double frame, justified page paragraphs, page medallion, swipe to turn pages. Line breaks follow the screen width (not the printed fifteen lines). Mockups: [`docs/design-proposals/2026-11-02-quran-qibla/`](design-proposals/2026-11-02-quran-qibla/README_AR.md). The Qibla design is decided in D18 | owner, 2026-11-02 | Quran |
| D18 | 2026-11-02 | **Qibla «المحراب»** (round 2 design «و»): a golden niche on the light «أُفق» page; the Kaaba slides toward its centre as the phone turns (±60° across the width, laid out left-to-right so it is never mirrored), «استدر يمينًا/يسارًا N°», bearing and distance to Makkah, green fill and one success haptic when within ±5°. Replaces the dark compass screen | owner, 2026-11-02 | Qibla |
| D19 | 2026-11-03 | **Noto Kufi Arabic replaces «خط ثمانية» for Home numbers** (supersedes the typeface in D15; Bold with Western digits stays). The owner could not add the Thmanyah files to the build. Noto Kufi Arabic Regular/Medium/Bold v2.110 (from notofonts, hinted TTF) is bundled in `App/Resources/NotoKufiArabic/` under the SIL Open Font License 1.1, with its notice shown in «المصادر والتراخيص» | owner, 2026-11-03 | Home |
| D20 | 2026-11-03 | **Screen transitions.** Tab bar (الرئيسية، القرآن، الأذكار، الصلاة، المزيد): **«كشف دائري»**, option 6 of the [tab demo](https://claude.ai/artifact/AdQwumbfnqFVwJdhBanoQt): the new tab appears through a circle growing from the tapped tab item, 520 ms, cubic-bezier(0.65, 0, 0.35, 1). Home shortcuts (القرآن، الأذكار، القبلة، المواقيت): **«طيران الأيقونة»**, option هـ of the [shortcut demo](https://claude.ai/artifact/7JsYyRD6wwA7Tr56sBNZWt), slowed at the owner's request: the icon flies and grows (×1.25) to the title corner of the new screen in 620 ms while the old screen fades out (280 ms after 110 ms). Home cards and buttons without an icon use that fade alone. The native tab bar stays; deep links switch without a transition; Reduce Motion turns both off | owner, 2026-11-03 | Home, tabs |
| D21 | 2026-11-03 | **The Quran tab opens on the mushaf** at the last reading position (Al-Fatihah when none), for easy access. Its top button «قائمة المصحف» leads to the hub (index, search, bookmarks, khatma, reciters) in place of a back button. Applies when the owner opens the tab (tab bar or a Home shortcut/card); widget links keep their own routes | owner, 2026-11-03 | Quran |
| D22 | 2026-11-03 | **Adhkar «وضع التركيز»** (option د of the [adhkar layouts demo](https://claude.ai/artifact/4dPxoYCzBWgQ22LvpZhxv6)): the «الأذكار والأدعية» banner is removed for a small header (title, section chips, today's progress). One dhikr per screen; scrolling stops exactly on the next one; long passages scroll inside their page. The counter sits fixed at the bottom. On completion: success haptic, gold ring, check mark and a short burst of dots, then the next dhikr slides in after 0.65 s. A closing page ends each section with the source. Sections without a daily counter count only while the app is open | owner, 2026-11-03 | Adhkar |
| D23 | 2026-11-03 | **«القبلة» replaces the «الصلاة» tab** (tabs: الرئيسية، القرآن، الأذكار، القبلة، المزيد; supersedes the tab list in the standing contract). Prayer times were already on Home. The prayer screen (times, «أُدّيت», city and method) opens from Home's «المواقيت» shortcut, pushed under a «مواقيت الصلاة» title without the old banner. `waqar://qibla` opens the Qibla tab. `waqar://prayer` and the prayer widgets open Home | owner, 2026-11-03 | Tabs, widgets |
| D24 | 2026-11-03 | **«المزيد» design «ج — اليوم الهجري»** plus a working **Hijri calendar**. A gradient card shows today's Hijri date, the Sunday–Saturday week, the nearest occasion and the next white days. It opens «التقويم الهجري»: a month grid with Gregorian day numbers, arrows for other months, today and the white days (13–15) highlighted, and a list of upcoming occasions. The occasions are fixed Hijri dates only: رأس السنة، عاشوراء، بداية رمضان، عيد الفطر، يوم عرفة، عيد الأضحى. The calendar is Umm al-Qura (iOS `islamicUmmAlQura`), computed in the prayer location's time zone. The screen notes that a month start can differ by a day from the moon-sighting announcement. The settings sit below as one compact list (الصلاة والموقع، الإشعارات، المصادر والتراخيص), followed by رمضان and المساجد القريبة marked «قريبًا», the privacy note and the version | owner, 2026-11-03 | More |
| D25 | 2026-11-03 | **The Hijri date on «المزيد» becomes a calendar leaf** (replaces D24's gradient card). It combines options «مع المواقيت» and «الوجهين» of the [leaf demo](https://claude.ai/artifact/HPVYbGNFerfDPft9AGXMBo). A green header with binding rings shows the month, plus «التقويم», which opens the calendar. **The front** shows the weekday, the Gregorian date in a corner box and the large Hijri day. Below them sit the month and year and a tag (occasion, white days, leaves left in the month, or how far the shown day is). Last comes a row of that day's six times, computed for the user's place; with no place, it says so instead of inventing times. The next prayer is highlighted. **The back** («اقلب») shows «ذكر اليوم»: eight general adhkar from the approved Hisn al-Muslim data (D16), shown verbatim, one per day in turn. Sideways swipes and the arrows turn the days; a forward turn tears the leaf off. «عودة لليوم» returns to today. Paper edges under the leaf thin out as the month ends. Reduce Motion turns the tear and the flip into plain changes | owner, 2026-11-03 | More |
| D26 | 2026-11-03 | **Default notifications after the first permission grant: «قبل الصلاة» (10 minutes before), «الأذان» and «الإقامة»** (supersedes "only the adhan"). «أذكار بعد الصلاة» and every other kind stay off until the user turns them on. The iqama is sent only for prayers whose iqama time the user entered; none is invented. Users who already saved a choice keep it. The owner found three notifications per prayer (adhan, iqama, after-prayer adhkar) too many and chose these three | owner, 2026-11-03 | Notifications |

### D10 — City selection and location coverage

1. **Manual city list, bundled offline, with search:**
   - **Saudi Arabia:** comprehensive coverage of cities and governorates.
   - **GCC countries:** UAE, Kuwait, Qatar, Bahrain, Oman, with major cities in each.
   - **Major international cities:** capitals and large cities worldwide, including common travel destinations.
2. **Offline search:** works with no network.
   - Matches Arabic and English names.
   - Arabic normalization: أ/إ/آ → ا, ة/ه, ى/ي, diacritics and tatweel ignored.
   - Prefix and contains matching; results show the country name.
3. **Data per entry:** Arabic name, English name, ISO country code, latitude/longitude and IANA time zone. Prayer days are computed in **that city's** time zone, never the device's.
4. **Worldwide GPS support:** with location permission, prayer times are computed for the user's actual coordinates anywhere in the world (offline Adhan calculation), with the time zone taken from the location. Travel updates follow the approved While Using / Always rules.
5. **Data source and rights:** the city list comes from a documented, redistributable dataset (e.g. GeoNames, CC BY 4.0, attribution required) with a recorded version and checksum. Arabic names get reviewed. Coordinates, names and time zones are never invented.
6. **Open item for Phase 06 (owner decision needed then):** the default calculation method outside Saudi Arabia. Umm al-Qura stays the default inside KSA, and the user can always override it.

## Identifiers (fixed)

| Item | Value |
|---|---|
| App | `com.saudux.waqar` |
| Widgets | `com.saudux.waqar.widgets` |
| App Group | `group.com.saudux.waqar` |
| GitHub | `saud-ux/waqar` (private), environment `testflight` limited to `main` |
| Existing Actions secrets | `ASC_KEY_ID`, `ASC_ISSUER_ID` (`ASC_PRIVATE_KEY` pending) |
| Existing Actions variables | `APPLE_TEAM_ID`, `APP_BUNDLE_ID` (= `com.saudux.waqar`) |
