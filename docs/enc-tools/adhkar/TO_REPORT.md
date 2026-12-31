# Corrections for IslamHouse.com: Hisn al-Muslim and related books

Thank you for publishing these books and for allowing their use. While comparing the translations with the Arabic we noticed the points below, and we share them in the hope that they help. We changed none of your texts. Item numbers are those of Hisn al-Muslim. "Row" is the `id` in the API (`cnt.islamhouse.com/api/v1/books/page-data/<book>`).

## 1. Missing text or files
- **Bengali PDF**, https://islamhouse.com/bn/books/2842275/ : the text layer has wrong letters when copied or read by a program (for example "আল্লাি" instead of "আল্লাহ", "থি" instead of "হে"). A Word file or a new PDF would help readers who search or use screen readers.
- **API, book 819** (Hisn al-Muslim, edition 2): `bn`, `bs` and `id` are listed as languages, but no translations are returned.
- **API, book 1170** (Ad-Du'a, edition 3), https://islamhouse.com/ar/books/2842390/ : `bn`, `es`, `ru`, `sw`, `tl` and `ur` are listed, but no translations are returned.
- **API, book 19**: page 6 answers "500 Internal Server Error".

## 2. Translation differs from the Arabic
- **Turkish**, https://islamhouse.com/tr/books/2846936/ : in items 92, 93 and the dhikr of the Day of Arafah (chapter 119), «لَهُ الْمُلْكُ» is not translated. The other places in the book have it ("Mülk O'nundur").
- **Russian**, https://islamhouse.com/ru/books/2846938/ : item 85 has «وَشَرَكِهِ» (his snares), but the translation says "многобожия" (polytheism), which belongs to «وَشِرْكِهِ» in item 109.
- **Urdu**, https://islamhouse.com/ur/books/2846918/ : the same in item 85, "اس کے شرک" (row 2616332).
- **Italian**, https://islamhouse.com/it/books/2829400/ : the same in item 85, "dal suo associare". In item 94, «وَزِنَةَ عَرْشِهِ» is not translated.

## 3. Only a transliteration, no meaning
- **Macedonian**, https://islamhouse.com/mk/books/2846947/ : items 91, 92, 93, 96, 98.
- **Tamil**, https://islamhouse.com/ta/books/411808/ (API book 819): items 72, 73, 80, 82, 87, 91, 93, 95.
- **Telugu**, https://islamhouse.com/te/books/370848/ (API book 819): items 72, 73, 87.
- **Georgian**, https://islamhouse.com/ka/books/2846937/ : items 11, 91, 105, 148, 241.
- **Turkish**, https://islamhouse.com/tr/books/2846936/ : items 10, 12 and the second half of 66.
- **Pashto**, https://islamhouse.com/ps/books/727736/ (API book 819): item 91 repeats only the Arabic.

## 4. Footnote marks and typing
- **Hindi**, https://islamhouse.com/hi/books/2842335/ : row 2616323 has the note mark [122] instead of [112]; row 2616680 (note 248) carries the text and number of another note, [62].
- **Dutch**, https://islamhouse.com/nl/books/2846933/ : row 2616349, the bracket after "[127" is not closed.
- **Gujarati**, https://islamhouse.com/gu/books/2836845/ : row 1269353, "]૧૬૭]" instead of "[૧૬૭]".
- **Tamil**, https://islamhouse.com/ta/books/411808/ : some note marks are without square brackets, for example "(107)" in row 1269217 and "146" in row 1269305.
- **Turkish, older edition**, https://islamhouse.com/tr/books/861/ : hyphens from old line ends remain inside words in the web reader, for example "fakirlik-ten" (item 82) and "şerrin-den" (item 79).
- **Malayalam**, https://islamhouse.com/ml/books/1083/ : the title of the page appears in an old font encoding ("akc[hjajsRy…").

## 5. Arabic text
- Item 98: «نَبَيِّنَا» should be «نَبِيِّنَا» (API books 819 and 12306, for example row 2616362), https://islamhouse.com/ar/books/2842277/
- Item 209: «لاِ يَمُوتُ» should be «لاَ يَمُوتُ» (API book 819, row 1269604).
- The hadith of istikharah: the words «فِي الْأُمُورِ كُلِّهَا كَمَا يُعَلِّمُنَا السُّورَةَ مِنَ الْقُرْآنِ، يَقُولُ:» are printed twice (API book 819, row 1269183).
