# لوحة وقار (waqar-panel-72k9.netlify.app)

The owner's panel as it is served: `index.html`, `/a/` (scripts, styles, pictures, named by their content),
`/notes/` (the notes page inside the panel), `panel-data.json`. Until 2026-12-24 it lived only on Netlify;
this folder is the copy taken from the site that day, plus the changes below. A file in `/a/` is cached for a
year, so a changed file gets a new name and `index.html` points at it.

## 2026-12-24: the safety layer

- Changes that are not published yet are kept on the device (IndexedDB `waqar-panel`) and come back when the
  panel opens again, with a message. Publishing clears them.
- «لون وشكل القوائم» and «التفاصيل الصغيرة» have no row in `app_config`; what is «published» of them is now
  kept on the device, so «انحفظ هنا» stays true after closing the page. They still do not reach the apps.
- An answer from Supabase that comes late no longer undoes what the owner already changed.
- A line under the header when the app's settings cannot be read or there is no network, with «جرّب الحين».
- «راجع وانشر» says before publishing when the owner is not signed in (button to the sign-in) or offline.
- Publishing before the settings were read says why, instead of «ما وصل».
- «رجّعه» in the review asks for a second tap.
- Phone: the page's name and «راجع وانشر» share one header row; messages come from the bottom and stay
  longer when they are long; the repeated «اضغط أي شيء تبي تعدّله» message is gone (the hint on the phone
  picture stays); the inactive tab in the header is easier to read.

Files: `a/38d4ba3e52f7.js` + `a/7723d20f6c27.css` (new; their names change with every edit, `index.html` has the current ones), `a/b359647427ec.js` (the link, was `8d2c0f3e4004.js`),
`a/d339d912ea98.js` (the panel, was `e3eaad7199a8.js`; now `a/4f6d688011bd.js`, see D254 below).

## 2026-12-24: lists, for the phone first

- Every list in the editor is one rounded card; a row that opens its own page has a small arrow and shows
  the press; a hidden row says «مخفي» and a row that cannot be hidden says «ثابت»; rows without a grip no
  longer touch the edge.
- The pages list: section names quieter, rows show the press.
- «راجع وانشر»: the sign-in / no-network notice is at the top, and «انشر للناس» stays at the bottom of the
  screen on the phone while the changes scroll.

## 2026-12-24: motion and touch

- Going into a row's page slides in and back slides the other way; the «المحتوى | الشكل» tabs cross-fade;
  a switch travels to its new side (the page is redrawn on every tap, so it used to jump); the buttons under
  the phone come in when the mode changes; «راجع وانشر» pops in and its count bumps; the review's cards and
  the notices rise in. Buttons shrink a little under the finger. All of it is off with «تقليل الحركة».
- Touch: fields are 16px on a phone (the iPhone zoomed into smaller ones and stayed zoomed), no double-tap
  zoom or grey tap flash on buttons, no text selection by a long press on a button, and pulling the page
  down no longer reloads it on Android.

## Uploading

`_headers` repeats what the site sent on 2026-12-24 (no indexing, no referrer, a year of cache for `/a/`), so
an upload of this folder alone keeps them. From the folder that holds the repo:
`netlify deploy --prod --dir docs/backend/panel-site` (the Netlify site is `waqar-panel-72k9`).

## 2026-12-25: «أدعية الحج والعمرة» (D254)

- `panel-data.json` has the ninth section `hajjUmrah` after `variousDuas`, its four adhkar, and «دعاء دخول السوق»
  (`MARKET_H209`) in «أدعية متنوعة»: 156 adhkar. The sections list of the panel is filled from this file.
- The panel script has the new name too (its built-in list of sections, its copy of the English words and
  its map of where each word is in the app): `a/4f6d688011bd.js` (was
  `a/d339d912ea98.js`), and `index.html` points at it.
- A published `adhkar.sections` list that does not name `hajjUmrah` shows it last, in the apps and in the
  panel, until the owner moves it and publishes.
- D255: six more adhkar in `hajjUmrah` from two official Saudi pages («بوابة القاصد» and «نسك»), in the order of the
  rites: `panel-data.json` has 162 adhkar. The panel script did not change.

## 2026-12-26: «التجويد» tab

- A third tab in the header after «التعديل» and «الملاحظات»: `/tajweed-notes/` in its own frame. On top, the link of
  the sheikh's colour review page (`/tajweed/`) with copy, share and open; under it what he sent from that page
  (rows of `public.feedback` with `device = tajweed-review`), one card per sending, with «تمّت» to mark it done.
  It uses the sign-in of «الملاحظات» (`waqar-inbox-session`); `#tajweed` opens it.
- `/notes/` leaves those rows out, so the app's notes and the sheikh's reviews do not mix.
- The tabs script: `a/d794615813a2.js` (was `a/52572c0b8e98.js`).
- Each review has «نسخ الآيات» and the list has «نسخ الكل» (the reviews not marked done, or all of them when every
  one is done): surah name, ayah, word, the word, its key `s:a:w`, and the note, one ayah per line.

## 2026-12-28: «المساعد» and «الأسماء» (D267)

- Two new tabs, each a page of its own like «التجويد»: `/assistant/` (`#assistant`) and `/names/` (`#names`). Both use the sign-in of
  «الملاحظات» and share `assistant/panel.js` (sign-in, reading, uploading, publishing), `assistant/rules.js` (what the apps accept) and
  `assistant/words.js` (a change said in words, before and after). Both keep their drafts on the device.
- «المساعد»: the owner writes a change; Claude prepares it through the edge function `panel-assistant`, whose tools run in this page
  (`assistant/brain.js`) on drafts; the owner reviews and presses «انشر». Religious text is taken only from the owner's own words, letter
  for letter, and this is checked in code. A setting changed elsewhere since the draft was made is not overwritten.
- «الأسماء»: every name with its meaning, verses (chosen from the mushaf), tafsir, hadith, photo, day and order, and how its pages
  look. A published list is a new file in `panel-files`, so the one before stays.
- The editor publishes only the sections changed in it (before, every row already on the server went up again, over what another page
  or device had published), and keeps the parts of a row it has no field for. A second answer from the server no longer adds rows twice,
  and the review shows one change as one change.
- «لون وشكل القوائم» and «التفاصيل الصغيرة» still only draw on this page; they now say to ask «المساعد».
- `assistant/app.json`, `names/names.json`, `names/verses.json` and `names/t/` are made from the app: `python3 docs/backend/panel-tools/build_data.py`,
  again whenever the app's words, adhkar, reciters, widgets, colours or names change. `names/f/` are the app's own share fonts (OFL) as woff2.
- Checks: `node --test docs/backend/panel-tools/*.test.mjs`.

### Turning the assistant on (1 and 3 done 2026-12-28 with the owner's yes; 2 is the owner's own step)

1. `docs/backend/2026-12-28-panel-assistant-D267.sql` in the Supabase project «waqar» (migration `d267_panel_assistant`).
2. Claude Console: a new API key in a workspace with a monthly spend limit. Supabase → Edge Functions → Secrets: `ANTHROPIC_API_KEY`
   (the owner adds it; never in a chat or in this repository). `ASSISTANT_MODEL` is optional: the model used until another is picked.
   The page's «النموذج والتفكير» offers the newest model of each kind the key can use, as the API lists them, and its efforts; the
   choice is kept on the device, and the function refuses any model that is not in that list.
3. Deploy `docs/backend/functions/panel-assistant` (it checks the caller itself with `is_waqar_owner()`).
4. Upload this folder.

## 2026-12-28: «التجويد» tab taken away (owner)

Only the tab: `/tajweed-notes/` (the reviews received) and `/tajweed/` (the sheikh's page) still open by their addresses, and nothing was deleted.

## 2026-12-28: the start page, and the tabs under the thumb (owner: «حسّن لوحة الإدارة … سهلة لي», «وبالبي سي بعد»)

- The panel opens on «البداية»: a search over the sections, the app's pages and its words (and, last, the same words handed to
  «المساعد», written in its box and not sent), what is not published yet, the new notes, what is changed most, and then every section
  by what it is for. What cannot reach the apps from here is folded at the end, with why. `#edit` is the editor; an address with no
  hash is the start page.
- The tabs are a bar at the bottom on a phone and a rail at the side on a computer (1000 px and wider). «التعديل» and «الملاحظات» carry
  their counts. On a computer the editor opens with its tools showing, the names are in two columns, and «/» goes to the search.
- «ملاحظات الناس» in the editor's list of pages showed two sample notes; it is hidden, and its address opens the real tab.
- Files: `a/dd1f2bcc6874.js` (tabs and start page), `a/588b4e73addc.css`. Publishing, drafts and the review did not change.
- Transitions: the mark behind the tab travels, a page comes in from its tab's side, the start page's cards rise once, numbers pop when
  they change. None of it with «تقليل الحركة».

## 2026-12-28: «التطبيق الحين»

- `#app`, opened from the first card of «البداية»: an iPhone and an Android phone, each with what is in it, for what people have now and
  for the version to come. The store's iPhone (version, date, words, pictures) is read from Apple's own lookup; the coming iPhone is the
  editor's drawing with the drafts in it; Android's pages are pictures its tests drew (`now/*.webp`). Below: what was published from
  the panel and whether it reaches anyone (App Store 1.0.4 does not read the panel; 1.0.5 is the first that does).
- **Keep `now/now.json` right:** when a build is uploaded, a version is released, or Android is on Google Play (`store`).
- Files: `a/2b24fe2980e7.js`, `a/90869921e233.css`; the tabs script is now `a/dd1f2bcc6874.js`.

## 2026-12-29: «ألوان التجويد» on the start page (D273)

- A card with a switch, under «التطبيق الحين»: `tajweed_button` shown to everyone or hidden, read from the server and published at once through
  `assistant/panel.js` (showing asks first, hiding does not). The row in «المميزات» still works. Searching «التجويد» finds the card.
- Files: `a/dd1f2bcc6874.js` (tabs and start page), `a/588b4e73addc.css`, `a/976c54a2881b.js`.

## 2026-12-29: «تنبيه الملاحظات الجديدة» (D278)

- A switch on the start page: a notification on that device for every new note, also while the panel is closed. On an iPhone the panel must be
  opened from its Home Screen icon (Apple allows it only there), with its own sign-in. «أرسل تنبيه تجربة» sends one at once.
- `sw.js` (at the top, never renamed) shows the notification and opens «الملاحظات» (the sheikh's reviews open `/tajweed-notes/`). It caches nothing.
- Turned on 2026-12-29, in this order: deploy `docs/backend/functions/feedback-notify` with verify_jwt off, run `docs/backend/2026-12-29-feedback-notify-D278.sql`,
  then upload this folder. No key is typed anywhere: the function makes the panel's signing key the first time.
- Files: `a/dd1f2bcc6874.js`, `a/588b4e73addc.css`, `sw.js`.

## 2026-12-31: rows give their place smoothly (D290)

- Dragging a row by its grip: the row it passes slides to its new place in 260 ms, and does not with «تقليل الحركة».
  File: `a/0473344dcd44.js` (was `4f6d688011bd.js`).
