# iOS work on `claude/dec26` not yet built or tried on an iPhone

The owner asked on 2026-12-26 to keep this list so it is not forgotten. All of it is committed and pushed, but none of it
has been compiled with Xcode, because the work here has no Xcode. Only `swiftc -parse` and the Linux tests were run.
Build it locally (never on GitHub, per the owner), try each item, then strike it out or delete the row.

| Commit | Decision | What to try on the iPhone |
|---|---|---|
| 1cfb7fa | D260 (phase 1), D261 | «الويدجت» page and editor; the Madinah 1421 printed mushaf |
| 79cf1e3 | D262 | The listening page no longer has the «القراء» tile |
| 1d3a619 | D263 | Daily dua sheet: seven days, swipe between them, «استمع / انسخ / شارك» |
| 5e97df0 | — | Scrolling «المزيد» feels lighter (card and calendar shadows moved onto their shapes) |
| 2fe8602 → 15b8f7d | — | Lazy pages under «المزيد», added and then reverted at the owner's request. Nothing should change. |
| 91d9170 | D260 (phase 2) | All 21 widgets take the look saved in the editor; «قريبًا» is gone; the qibla widget |
| 466e56e | D264 | «سمك الإطار» slider under «الزوايا» (0 to 6) replaces «إطار رفيع»; the line shows on every widget |
| f7c7604 | D265 | Every app text in simple فصحى (149 strings); the English words file follows |
| (not pushed) | D266 | «أسماء الله الحسنى»: the square on Home, the name page (strip, date, verse, reminder and its tap), all names with search, the share card with each choice, light/dark/olive, a small iPhone; the app grew by about 20 MB of photos |
| (not pushed) | D267 | The panel's `look`, `defaults`, `numbers`, `lists` and `names_of_allah` on the iPhone: about 50 screens' files changed by one pattern (corners and text sizes through `WaqarLook`), small parts hidden, page text sizes (`waqarPage`), the announcement's picture and days, one-day reminders, new `opens`. Only the files with no screen in them were type-checked (Linux, stand-ins for Apple's modules); the screens were only parsed. Build first, then look at Home, «المزيد», the mushaf, a page at `text` 1.3 and `corners` 0 and 2, and `PanelD267Tests` |

Known limits to check rather than report as bugs:
- The qibla widget points north-up.
- Wird's «تم» shows the khatma %.
- The panel's photo is not drawn in a styled look.
- On iOS the border line follows the system's corner radius, so «الزوايا» doesn't change it.

Words set on the control panel for any of the 149 renamed strings are keyed by the old text and need re-keying.

Earlier iOS commits (D249–D259, 2026-12-25) may already have been built by the owner. Ask if unsure.
