# D243: everything the panel can change, for the next app update (iPhone and Android, the same rules)

Owner, 2026-12-23: «ابغاك تخلي اي شيء قابل يتغير تسويه عشان بالتحديث الجاي».
Builds on D240 (app_config reader) and D242 (live socket, adhan_sounds). Every key below is one more row in
`public.app_config` (key → jsonb value), read with the others and live like them. Each area reads its own key from
`WaqarAppConfig.value(key)` (iPhone, `raw`) / `AppConfig.raw[key]` (Android). Same rules everywhere:

- A missing key, or a value that is not the shape below, leaves the app exactly as today. Each key alone; inside a
  list, a bad item is skipped and the rest is used. Unknown fields and unknown ids are ignored.
- Texts are shown as written (no tr()); text limits: title 60, subtitle/when 80, body 400 unless said.
- Nothing here may change the Quran text: every verse is read from the bundled mushaf by "surah:ayah".
- Files (images, language files) are in the public bucket `panel-files`:
  `https://oirphxkoynjmqwaloexa.supabase.co/storage/v1/object/public/panel-files/<path>`; a field `image`/`file`
  holds `<path>` (1–120 of A–Z a–z 0–9 . _ - /, no `..`). Images jpeg/png/webp ≤ 5 MB, downloaded and cached;
  until one is on the phone, show the item without it (or the app's own picture).
- `opens` (where a tap goes) is one of: "none", "quran", "adhkar", "qibla", "prayer_times", "ramadan", "umrah",
  "share_cards", "wallet_cards", "notifications", "adhan_sound", "calendar", "page:<page id>", or an
  `https://` address (same check as D240's link). Unknown → "none".

## A. Home, More, pages, switches, wallet list

### home_sections (extends D240)
Ids: "prayer_times", "ramadan", "shortcuts", "title" (the «يومك» heading), "friday", "reading", "progress",
"verse", and owner cards "card-<a-z0-9->". `{"id", "hidden": true}` as in D240. When the list holds any of the
first four ids, the whole Home below the photo follows the list (the announcement stays right under «يومك»);
otherwise Home is as today (D240 apps keep working: they only know the last four). "ramadan" still shows only in
Ramadan. Owner card: `{"id":"card-eid","title":"…","body":"…","image":"<path>","opens":"…"}` (title or body
needed), drawn like the existing «يومك» cards.
`shortcuts`: optional field `"items": ["quran","adhkar","qibla"]` order/subset (at least one).

### features (extends D240)
New switches, missing = on, only false turns off: "umrah" (More row), "ramadan" (More row and Home card),
"share_cards" (every way into the share page: More row, verse share, Friday card share, «خصّص البطاقة»),
"wallet_cards" (More row), "dhikr_share" (the share-a-dhikr-by-message button), "feedback" (the feedback card in
More), "recitations" (the listening side of the Quran tab; the mushaf stays). The three D240 names keep working.

### tajweed_button (file 104 ٣)
A row of its own, `true` or `false`; unlike `features`, missing (or anything but a JSON `true`) = hidden. `true`
shows the small coloured-dots button beside the bookmark in the mushaf's top bar. The colours are in the
apps from D273 (the King Fahd Complex's «QPC Hafs Tajweed»); before it the button only turned its own state on and off.
The panel has it on «البداية» («ألوان التجويد»), published at once. iPhone `WaqarTajweed.isOffered`, Android `Tajweed.isOffered`.

### more_rows
`[{"id","title"?,"subtitle"?,"hidden"?}]` in order. Ids: "prayer_times", "location", "notifications",
"adhan_sound", "ramadan", "umrah", "share_cards", "wallet_cards", "widgets", "language", "appearance",
"lock_widget_text", "feedback", "licenses", "calendar". "location", "notifications", "licenses" cannot be hidden.
D260: "widgets" is «الويدجت» (last row of «التطبيق»); on iPhone the Lock Screen text size moved into it, so the
iPhone no longer has "lock_widget_text" (the id is ignored there).
Not listed → after, in the app's order. New rows: `{"id":"link-<a-z0-9->","title","subtitle"?,"opens"}`.
A feature switch that is off still hides its row.

### pages
`[{"id":"<a-z0-9->{1,40}","title","hidden"?,"blocks":[…]}]`, at most 20 pages, 30 blocks each. Blocks:
`{"h":"heading"}`, `{"p":"paragraph ≤ 1200"}`, `{"image":"<path>"}`, `{"button":"label","opens":"…"}`,
`{"verse":"2:255"}` (text from the mushaf, with its reference), `{"dhikr":"MORNING_H83"}` (from the adhkar file).
A page opens from `opens: "page:<id>"` (Home card, More link row, announcement, button). A plain scrolling page
in the app's style, with the back button; a hidden page does not open.

### announcement (extends D240)
Optional `"opens"` (as above) besides `"link"`; `opens` wins when both are there.

### wallet_cards
`[{"id","name"?,"when"?,"color"?: "#RRGGBB","hidden"?}]` in order; ids kursi, morning, evening, travel, sleep,
home, qadr. Changes the list in the app (names, «متى», colours, order, hiding). The .pkpass a person adds is still
the signed file from waqarapp.com (changing it needs re-signing, docs/wallet/build_passes.py).

## B. Adhkar, share texts, daily, occasions, reciters, languages

### adhkar
```
{"sections": [{"id":"morning","title"?,"hidden"?}, …],          // order of the 9 sections; ids as in code
 "entries":  {"MORNING_H83": {"count"?: 1–100, "hidden"?: true, "text"?: "…", "source"?: "…"}},
 "order":    {"morning": ["MORNING_H78", "x-…", …]},             // order inside a section; not listed → after
 "added":    [{"id":"x-<a-z0-9->","section":"morning","text":"… ≤ 1500","count":1–100,"source":"… (required)"}]}
```
`text` may replace an entry only when the entry has no Quran segment (a Quran part is never typed by hand);
otherwise ignored. Added entries show like the others (counter, source line).

### share_texts
`{"dua": ["2:201","WUDU_AFTER_H14",…], "dhikr": ["MORNING_H78",…], "friday": ["18:10",…]}`. Each list, when
valid and not empty, replaces that list in the share page, in order. Items: "surah:ayah" (must exist in the
mushaf) or an adhkar entry id (built-in or added). The rules the app already has (e.g. length limits) still apply.

### daily
`{"verses": ["13:28",…], "duas": ["37:100",…]}` "surah:ayah" only. Replaces the list «آية اليوم» / «دعاء اليوم»
pick from (same day rule: dayIndex % count). Widgets use the same lists.

### occasions
`[{"id","title"?,"month":1–12,"day":1–30,"hidden"?}]`. Built-in ids: hijri_new_year (1/1), ashura (1/10),
ramadan_start (9/1), eid_al_fitr (10/1), arafah (12/9), eid_al_adha (12/10). New: `"id":"o-<a-z0-9->"` with
title, month, day. Shown in the Hijri calendar like today's.

### reciters
`[{"id","name"?,"hidden"?,"image"?}]` in order; built-in ids as in code. A new reciter:
`{"id":"r-<a-z0-9->","name","image"?,"base":"https://server…mp3quran.net/…/"}`: surah n plays
`<base><nnn>.mp3` (001–114); `base` must pass the existing mp3quran host rule (https, mp3quran.net or a
sub-domain, no query). At least one reciter stays shown. The widget list follows the same order.

### languages
`[{"code":"fr","name":"Français","rtl":false,"file":"<path>.json"}]`: a file of {"Arabic key": "word"} like the
English one (≤ 2 MB). The language shows in the language picker once its file is downloaded; words missing in
it fall back to Arabic; the `{}` rule of D240 applies. Arabic and English stay built in.

## C. Reminders, prayer offsets, Umrah points, cities, colours, the panel's widget

### reminders
`{"<kind>": {"title"?, "body"?, "minutes"?, "time"?: "HH:MM"}}` kinds: adhan, before_prayer, iqama,
after_prayer, morning_adhkar, evening_adhkar, daily_quran, last_third, friday, iftar. title/body: the same number
of {} as the app's own text, else ignored. minutes (0–120) / time: the default for people who never changed it.
Notices are scheduled again when this changes.

### custom_reminders
`[{"id":"c-<a-z0-9->","title","body","time":"HH:MM","days":[0–6] (0 = Sunday; empty = every day),
"active"?: bool}]`, at most 10. Shown in the notifications page as rows the person can switch off (on by default
once notifications are allowed), scheduled as local notices with the system sound.

### prayer_offsets
`{"fajr":0,"sunrise":0,"dhuhr":0,"asr":0,"maghrib":0,"isha":0}` whole minutes −3…3 (else 0), added on top of the
calculation (Ramadan's Isha +30 stays). Shown times, notices and widgets all use them.

### umrah_points
`{"black_stone":{"lat","lon"},"green_light":{…},"safa":{…},"marwa":{…}}` each point used only if within 5 m of the
app's own value; else the app's own.

### quick_cities and extra_cities
`quick_cities`: `[108410, 104515, …]` GeoNames ids from the bundled cities file, in order (2–16).
`extra_cities`: `[{"id":"x-<a-z0-9->","name_ar","name_en","country":"SA","lat","lon","zone":"Asia/Riyadh"}]`
(zone must be a known time zone), at most 50; found in the city search and allowed in quick_cities by id.

### colors
`{"light":{"accent","gold","page","ink"},"dark":{…}}` "#RRGGBB". Replaces the central tokens (iPhone
WaqarHorizon/WaqarTheme, Android Horizon/WaqarPalette) at runtime, and every screen that has its own copy of the
same colour should read the token instead. A pair with too little contrast (ink on page under 4.5:1) is ignored.
Widgets follow on their next refresh. The olive mode stays as it is.

### panel_widget
`{"style":"photo_text"|"big_text"|"number_title","title","body","number"?,"image"?,"opens"?}`: one new widget
kind «من وقار» (small and medium) on both platforms that draws this; with the key missing it shows the daily
verse. Updated when the app reads the key (and on its normal refresh).

## Not in this update (and why)
- Push to everyone: needs every phone's token on the server and Firebase on Android (owner accounts first).
- «التفاصيل الصغيرة» sizes, positions and icons of single parts: every screen would need an override layer. Their
  words already change through `strings`.
- The Quran file, the app icon, name, permission texts, store page: fixed inside the build or by the stores.
