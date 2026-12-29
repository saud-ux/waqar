# Tajweed source: QPC Hafs Tajweed (owner's upload, 2026-12-26)

- `qpc-hafs-tajweed.json.gz` holds the QUL file «QPC Hafs Tajweed», which the owner uploaded to the build chat as
  `qpc-hafs-tajweed.json`. It is gzipped here because the repo refuses files over 5 MB.
  - Unzipped: 11,044,881 bytes, SHA-256 `cd0b16e25cd69dbfddad11c5d2fb509c1f252bb6ccb249cf74f224a6d10908b7`.
  - Unzip with `gunzip -k qpc-hafs-tajweed.json.gz`.
  - Shape: a JSON object keyed `"surah:ayah:word"`. Each value has `id` (word number across the whole mushaf),
    `location` and `text`. `text` is the Hafs word, with `<rule class=NAME>…</rule>` around each coloured letter. An item
    whose text is only Arabic digits is the end-of-ayah number.
- Second source, approved by the owner, used to check the page: api.alquran.cloud, edition `quran-tajweed`.

## The scripts that built the review page (panel-site/tajweed/)
They are kept as they were run. Each reads the JSON from the build chat's scratch folder, so set the `S` path in each one
before running it.
- `addsec.py`: the rule → colour map and `word()`, which turns a QPC word into coloured spans. Used for every section of
  the page. `madda_normal` is left uncoloured.
- `fix.py`, `fix2.py`: one-off corrections. A ghunna on a doubled letter after idgham takes «إدغام بغنّة» or
  «إدغام شفوي», as in the Complex's mushaf.
- `cmp.py`: compares QPC with the second source.
- `gen.py`: maps QPC word `id`s onto the app's Madinah 1421 page database (`waqar_madinah_1421.sqlite`, line `first_word`
  … `last_word`). This is the link for putting the colours in the apps.

## Colours shown (tajweed-mushaf convention: a colour shows how the letter is read)

| Rules | Colour |
|---|---|
| مد لازم | `#8E1616` |
| مد ٤ أو ٥ (متصل ومنفصل) | `#D7262C` |
| مد عارض | `#EB7A12` |
| غنّة، إخفاء، إدغام بغنّة، إقلاب، إخفاء شفوي، إدغام شفوي | `#14964A` |
| قلقلة | `#1B9AD8` |
| إدغام بلا غنّة، لا يُنطق (همزة الوصل، اللام الشمسية، الحرف الساكت، المتجانسين والمتقاربين) | `#A2A6AA` |

## Rendering note
In the KFGQPC Hafs font the Name of Allah is a ligature, so a colour on its «ٱل» paints the whole word. The web page
turns ligatures off only for coloured words that contain لله (`font-variant-ligatures:none`). Turning off `rlig` alone
does not help. The apps need the same care.

## Status
The sheikh's review is open:
- He has not approved the colours yet.
- He asked whether one green for every ghunna rule is right. The owner asked him whether he wants a colour per rule, or
  a named mushaf's colours.
- Owner's rule: «لا تلون من عندك اعتمد على المصادر فقط».
