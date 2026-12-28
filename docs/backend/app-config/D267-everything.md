# D267: everything the owner can change without a store update

Owner, 2026-12-28: «ابي يكون عندي فل كنترول على كل شيء ممكن يتعدل … بدون الحاجه اني انزل تحديث». Builds on
`D243-apps.md`; the same rules (a missing key or a wrong value leaves the app as it is; each field alone; Quran text never
from here). The new rows need no change on the server: `app_config` and the bucket `panel-files` already take them.
The whole answer may now be 1 MB (was 256 KB), and a language 2000 words (was 500). `docs/backend/panel-site/assistant/rules.js`
says the same rules in code, and refuses what the apps would silently ignore.

## look
```
{"colors": {"light": {"card": "#FFFFFF", "#2B5A3C": "#203A5C"}, "dark": {…}, "olive": {…}, "all": {"#D6A954": "#…"}},
 "corners": 0–2, "text": {"all": 0.8–1.4, "home": …}, "size": {"all": 0.85–1.2, …}, "hide": ["home.bell"], "new": ["widgets", "badr"]}
```
- `colors`: a name (page, card, ink, muted, accent, on_accent, gold, soft, track, hero_top, hero_bottom, gold_soft, gold_ink,
  chip) or any colour the app draws, as it is in the code. `all` takes only the app's own colours. When ink on page or card is
  under 4.5:1, muted under 3:1, or on_accent on accent under 4.5:1, that look's colours are all ignored. D243's `colors` wins
  for its four.
- `corners` multiplies every fixed corner. `text` and `size` are for every page or one of: home, quran, listening, adhkar, qibla,
  more, prayer, settings, ramadan, umrah, calendar, share, names, widgets. The page of the mushaf being read takes nothing from
  `look`. `size` draws everything larger on Android; on the iPhone only words and icons. Sheets keep the app's own sizes on Android.
- `hide`: the ids in `PanelLook.Part` (Android) / `WaqarPanelLook.Part` (iPhone). `new`: what carries «جديد»; `[]` removes all.
- iPhone: a fixed colour changed under `all`, and a corner kept in a constant, show from the next opening; the rest at once.

## defaults
What a person has until they choose: `appearance`, `adhan_sound`, `reciter`, `reader_text`, `adhkar_text`, `share_font`, `share_text`,
`lock_notice` (Android), `ramadan_notice`, `settings_night`, `share_logo`, `share_name`, `share_friday_note`, and `notices` (the kinds on after
the first permission). A choice that was made never changes; someone who uses the app and never chose does change. iPhone: from
the next opening. The calculation method and the kind of mushaf are not here on purpose.

## numbers
`entered_minutes` 5–60 (30), `sleep_short` 5–60 (15), `sleep_long` 10–180 (30), `controls_seconds` 1–15 (2.5), `adhkar_next_seconds` 0.2–5
(0.65), `iftar_minutes` 5–60 (20), `city_suggestions` 4–40 (12).

## lists
Adhkar by id only, never text: `calendar_dhikr`, `iftar_dua`, `tasbih` (Android), `widget_morning`, `widget_evening`. In order and hidden,
`{"order": [ids], "hide": [ids]}`: `share_templates`, `share_fonts`, `widgets`. Nothing left is the app's own list.

## names_of_allah
```
{"file": "names/<fingerprint>.json", "visible": true, "home": true, "reminder": {"title", "body", "time": "08:00"}, "words": {"الشرح": "…"},
 "show": {"strip": false}, "font": "amiri", "name_size": 0.6–1.5, "text_size": 0.6–1.5, "card": {"texts": ["ayah", "tafsir", "both", "none"], "first": "tafsir"}}
```
`file` is the whole list in the shape of `waqar_names.json`, with `image` (a photo in `panel-files`), `hidden`, `hadith`, `hadithSource`,
`meaningSource` for a name and `title` for the list; its order is the order of the days. Verses are surah and ayah; their words
come from the bundled mushaf. `visible` decides for store builds in place of `reviewed`; test builds always show the names.

## Added to older keys
- `announcement`: `image`, `from`, `until` (`yyyy-MM-dd`, both days included).
- `custom_reminders`: `date`, that day only.
- `opens`: also `widgets`, `location`, `names`, and the app's own links (`waqar://quran/page/293`, `waqar://adhkar/evening`, …).
- `strings.en` may translate the owner's own texts (cards, pages, announcement, rows), by their exact Arabic.
- `features.recitations` off now also takes the listening buttons of the mushaf; `ramadan` off also takes the lock screen countdown.
  `more_rows` titles also reach the language and feedback cards.

## What always needs a new version
The app's name and icon, permission messages, the store page, a new kind of screen or widget, new native code. Never from here,
for the safety of worship: Quran text, fonts and surah names, calculation methods and angles, the qibla, the Umrah's steps.

## Known gaps
Icons of rows and tabs, the tabs' order, the shapes of the lists, colours inside the Home Screen widgets, the counted nouns
(يوم، يومين…), the panel's words inside the iPhone widgets, `tasbih` and `lock_notice` on the iPhone (it has neither), and what a tap on an owner's reminder opens.
