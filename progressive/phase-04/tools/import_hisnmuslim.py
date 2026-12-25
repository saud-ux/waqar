#!/usr/bin/env python3
"""Builds the bundled adhkar dataset from the hisnmuslim.com API snapshot (owner decision D16).

* Input: `data/hisnmuslim_snapshot/` (raw API JSON as downloaded, checksums in MANIFEST.json) and
  the bundled official KFGQPC Hafs database.
* Text outside ﴿…﴾ is kept exactly as the site publishes it; only runs of whitespace are collapsed.
* Every ﴿…﴾ passage must match whole consecutive verses of the official text (spelling and
  diacritics ignored for the comparison). It is then stored as a verse reference, so the app shows
  the KFGQPC Uthmani text, never the site's spelling. A passage that is not whole verses stays as
  the site's text only when it is listed in QURAN_KEPT_AS_TEXT with the reason; any other mismatch
  stops the build. Nothing is guessed.
* The repetition count follows the site's REPEAT field, except H83 morning/evening: the official\n  government Hisn al-Muslim text explicitly says seven times. This audited override is pinned\n  below rather than silently modifying the generated JSON.

* Owner decision D193 (2026-12-07) adds «الرقية الشرعية» and «أدعية المرض». Their Hisn chapters
  (48, 53, 124) are not in the API snapshot and hisnmuslim.com could not be reached, so they come
  from a public mirror of the same data (`data/hisnmuslim_mirror/`, checksummed). The mirror is
  only trusted after it matches every chapter of the API snapshot exactly. The ruqyah verses are
  verse references only (RUQYAH_QURAN), shown from the official KFGQPC text.

* Owner decision D254 (2026-12-25) adds «دعاء دخول السوق» (chapter 98, in «أدعية متنوعة») and the
  section «أدعية الحج والعمرة» (chapters 115, 117, 118, 119), from the same checksummed mirror. Only
  the words to say are stored (WORDS_ONLY, SPLIT_PHRASES); chapters 116, 120 and 121 describe an act
  without words to recite and are left out.

* Owner decision D255 (2026-12-25) adds six duas of tawaf, Zamzam and sa'i to «أدعية الحج والعمرة», from
  two official Saudi pages kept as downloaded in `data/gov_hajj_umrah/` (checksummed): «بوابة القاصد»
  (services.prh.gov.sa) and «نسك» (nusuk.sa). The words are cut out of the stored page by its own
  lead-in (GOV_DUAS); nothing is typed, and no grading is added.

Run: python3 progressive/phase-04/tools/import_hisnmuslim.py [--check]
"""
from __future__ import annotations

import hashlib
import html
import json
import re
import sqlite3
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SNAPSHOT = ROOT / "data" / "hisnmuslim_snapshot"
MIRROR = ROOT / "data" / "hisnmuslim_mirror"
QURAN_DB = ROOT.parents[0] / "phase-08/WaqarXcodeStarter/App/Resources/Quran/waqar_hafs.sqlite"
OUTPUTS = [ROOT / "data/waqar_adhkar_candidates_ar.json",
           ROOT / "Sources/WaqarAdhkarCore/Resources/waqar_adhkar_candidates_ar.json"]
RELEASE = ROOT / "data/public_release.json"

REVIEW_DATE = "2026-11-02"
REVIEWER = "مالك التطبيق (saud-ux) — قرار الاعتماد D16"
EVIDENCE_URL = "https://hisnmuslim.com/api/husn.json"
SITE = "https://hisnmuslim.com"
RISALA = "https://risala.prh.gov.sa/ar/content/51"
MOIA = "https://ebook.moia.gov.sa/lib/book/77"
# D193: the sections «الرقية الشرعية» and «أدعية المرض», approved by the owner on 2026-12-07.
D193_REVIEWER = "مالك التطبيق (saud-ux) — قرار الاعتماد D193"
D193_DATE = "2026-12-07"
D195_REVIEWER = "مالك التطبيق (saud-ux) — قرار الاعتماد D195"
D193_CATEGORIES = {"ruqyah_quran", "ruqyah_sunnah", "sick_quran", "pain", "sick_wellbeing", "calamity"}
# D195: more of what the sick person says for themselves, each with a source (owner, 2026-12-07:
# «تاكد اذا فيه ادعيه مثل كذا بمصدر قوي»), approved with the others on the same day.
# D196: «الرقية الشرعية» rebuilt on the owner's list (2026-12-07: «تاكد من هذي الرقى واذا كانو كلهم صح
# خلهم هم الاساس»): 18 Quran passages, then the prophetic ruqyah from Hisn al-Muslim and, where Hisn
# al-Muslim does not have it, from Riyad al-Salihin as Ibn Baz's site gives it (data/binbaz_riyad).
D196_CATEGORIES = {"ruqyah_visit", "ruqyah_pain", "ruqyah_prophet", "ruqyah_stop", "ruqyah_fear",
                   "ruqyah_shayatin", "ruqyah_sleep", "ruqyah_jibril"}
D196_REVIEWER = "مالك التطبيق (saud-ux) — قرار الاعتماد D196"
RIYAD = ROOT / "data" / "binbaz_riyad"
RIYAD_CATEGORIES = {"ruqyah_prophet": 902, "ruqyah_jibril": 908}
WHOLE_SURAHS = {109, 112, 113, 114}
D195_CATEGORIES = {"sick_distress", "sick_worry", "sick_hardship", "sick_trust", "sick_hawqala"}
# D254: «دعاء دخول السوق» in «أدعية متنوعة», and the section «أدعية الحج والعمرة» (owner, 2026-12-25).
D254_CATEGORIES = {"market", "hajj_talbiyah", "hajj_corners", "hajj_safa_marwa", "hajj_arafah"}
D254_REVIEWER = "مالك التطبيق (saud-ux) — قرار الاعتماد D254"
D254_DATE = "2026-12-25"
# D255: more duas of the Umrah's rites, from two official Saudi pages (owner, 2026-12-25: «اكثر بس
# اشياء تبع الحكومه السعوديه»). Per category, in order: (id key, page file, title, the paragraph's words
# before the dua, its words after it). The whole paragraph must be exactly before + dua + after, so
# the dua is the page's own words, letter for letter. The titles say «من الدعاء…»: the official Umrah
# booklet (risala.prh.gov.sa) says tawaf and sa'i have no prescribed dua.
GOV = ROOT / "data" / "gov_hajj_umrah"
D255_REVIEWER = "مالك التطبيق (saud-ux) — قرار الاعتماد D255"
D255_DATE = "2026-12-25"
GOV_DUAS = {
    "hajj_tawaf_start": [
        ("NUSUK", "nusuk_duas.html", "من الدعاء في بداية الطواف", "• في بداية طوافك: «", "»."),
        ("PRH", "prh_adiya.html", "من الذكر في بداية الطواف", "إذا أخذ في الطواف قال: ", ". رواه ابن ماجه."),
    ],
    "hajj_tawaf": [
        ("PRH", "prh_adiya.html", "من الدعاء في الطواف", "ويقول في الطواف: \"", "\" أخرجه الطبراني."),
        ("NUSUK", "nusuk_duas.html", "من الدعاء في الطواف", "• خلال طوافك: «", "»."),
    ],
    "hajj_zamzam": [
        ("PRH", "prh_adiya.html", "من الدعاء عند شرب ماء زمزم",
         "إذا شرب زمزم استحب له الدعاء بالشفاء ونحوه، قال ﷺ: زمزم لما شرب له. وكان ابن عباس إذا شرب دعا بقوله: ", "."),
    ],
    "hajj_sai": [
        ("NUSUK", "nusuk_duas.html", "من الدعاء في السعي", "وطوال سعيك تردد: «", "»."),
    ],
}
KFGQPC = "https://qurancomplex.gov.sa/quran-dev/"
KFGQPC_DOWNLOAD = "https://download.qurancomplex.gov.sa/resources_dev/kfgqpc_hafs_v30.zip"

# (category id, Arabic title, Hisn chapter, counter reset bucket). Same categories as before, plus
# «الذهاب إلى المسجد» (chapter 12) in the mosque section.
CATEGORIES = [
    ("wake", "أذكار الاستيقاظ", 1, "other"),
    ("restroom_entry", "دخول الخلاء", 6, "other"),
    ("restroom_exit", "الخروج من الخلاء", 7, "other"),
    ("wudu_before", "قبل الوضوء", 8, "other"),
    ("wudu_after", "بعد الوضوء", 9, "other"),
    ("home_exit", "الخروج من المنزل", 10, "other"),
    ("home_entry", "دخول المنزل", 11, "other"),
    ("mosque_going", "الذهاب إلى المسجد", 12, "other"),
    ("mosque_entry", "دخول المسجد", 13, "other"),
    ("mosque_exit", "الخروج من المسجد", 14, "other"),
    ("after_prayer", "أذكار بعد الصلاة", 25, "after_prayer"),
    ("morning", "أذكار الصباح", 27, "morning"),
    ("evening", "أذكار المساء", 27, "evening"),
    ("sleep", "أذكار النوم", 28, "sleep"),
    ("distress", "دعاء الكرب", 35, "other"),
    ("rain", "دعاء نزول المطر", 64, "other"),
    ("iftar", "دعاء الإفطار", 68, "other"),
    ("food", "قبل الطعام", 69, "other"),
    ("travel", "دعاء السفر", 96, "other"),
    # D254: the last of «أدعية متنوعة».
    ("market", "دعاء دخول السوق", 98, "other"),
    # D254: «أدعية الحج والعمرة», in the order of the rites and of Hisn al-Muslim.
    ("hajj_talbiyah", "التلبية", 115, "other"),
    # D255. Chapter 0: official pages, not Hisn chapters; placed by the order of the rites.
    ("hajj_tawaf_start", "بداية الطواف", 0, "other"),
    ("hajj_tawaf", "الطواف", 0, "other"),
    ("hajj_corners", "الدعاء بين الركن اليماني والحجر الأسود", 117, "other"),
    ("hajj_zamzam", "شرب ماء زمزم", 0, "other"),
    ("hajj_safa_marwa", "دعاء الوقوف على الصفا والمروة", 118, "other"),
    ("hajj_sai", "السعي", 0, "other"),
    ("hajj_arafah", "الدعاء يوم عرفة", 119, "other"),
    # D193. Chapter 0: verses of the Quran, not a Hisn chapter.
    ("ruqyah_quran", "آيات الرقية", 0, "other"),
    # D196, in the owner's order.
    ("ruqyah_visit", "الدعاء للمريض", 49, "other"),
    ("ruqyah_pain", "ما يقول من أحس وجعا في جسده", 124, "other"),
    ("ruqyah_prophet", "رقية النبي ﷺ", 0, "other"),
    ("ruqyah_sunnah", "ما يعوذ به الأولاد", 48, "other"),
    ("ruqyah_stop", "الاستعاذة بكلمات الله التامات", 104, "other"),
    ("ruqyah_fear", "دعاء الفزع", 30, "other"),
    ("ruqyah_shayatin", "ما يقول لرد كيد مردة الشياطين", 128, "other"),
    ("ruqyah_sleep", "اللهم رب السموات السبع", 28, "other"),
    ("ruqyah_jibril", "رقية جبريل عليه السلام", 0, "other"),
    # «أدعية المرض» are what the sick person says for themselves (owner, 2026-12-07), in this order.
    ("sick_quran", "دعاء أيوب", 0, "other"),
    ("pain", "ما يقول من أحس وجعا في جسده", 124, "other"),
    ("sick_wellbeing", "سؤال العافية", 27, "other"),
    # D195: the same chapters as elsewhere in the app, here for the sick person.
    ("sick_distress", "دعاء الكرب", 35, "other"),
    ("sick_worry", "دعاء الهم والحزن", 34, "other"),
    ("sick_hardship", "دعاء من استصعب عليه أمر", 43, "other"),
    ("sick_trust", "حسبنا الله ونعم الوكيل", 36, "other"),
    ("sick_hawqala", "لا حول ولا قوة إلا بالله", 130, "other"),
    ("calamity", "دعاء من أصيب بمصيبة", 53, "other"),
]

# D193: of chapter 27, only the two items that ask for wellbeing («اللهم عافني في بدني…» and
# «اللهم إني أسألك العفو والعافية…») go in «أدعية المرض»; the rest stay morning and evening adhkar.
ONLY_ITEMS = {"sick_wellbeing": {82, 84},
              # D195: of chapter 36 only «حسبنا الله ونعم الوكيل»; of chapter 130 only the hawqala.
              "sick_trust": {128}, "sick_hawqala": {260},
              # D196: of chapter 49 only «أسأل الله العظيم…»; of chapter 28 only «اللهم رب السموات السبع…».
              "ruqyah_visit": {148}, "ruqyah_sleep": {107}}

# D193: Hisn chapters read from the checksummed mirror (not in the API snapshot). D254: 98, 115–119.
MIRROR_CHAPTERS = {30, 34, 36, 43, 48, 49, 53, 98, 104, 115, 117, 118, 119, 124, 128, 130}

# D193: the ruqyah verses, in this order: (surah, from, to, times, title). Whole surahs other than
# al-Fatiha (whose first verse is the basmala) open with «بسم الله الرحمن الرحيم», as in D65.
# D193: «أدعية المرض» opens with the prayer of Ayyub (Al-Anbiya 83), from «أَنِّي» (word 5): the words
# the sick person says for themselves, without the verse's opening narration «وأيوب إذ نادى ربه»
# (owner, 2026-12-07: «بس هذا كيف اقوله لنفسي»).
SICK_QURAN = [(21, 83, 83, 1, "دعاء أيوب عليه السلام"),
              # D195: the sick person reads these over themselves too (owner: «نعم، كررها»), as in the ruqyah.
              (1, 1, 7, 1, "سورة الفاتحة"),
              (2, 255, 255, 1, "آية الكرسي"),
              (112, 1, 4, 3, "سورة الإخلاص"),
              (113, 1, 5, 3, "سورة الفلق"),
              (114, 1, 6, 3, "سورة الناس")]
# Only «أدعية المرض» cuts the verse; the ruqyah reads Al-Anbiya 83–88 whole, as on the owner's list (D196).
SICK_FROM_WORD = {(21, 83): (5, "أني")}

RUQYAH_QURAN = [
    (1, 1, 7, 1, "سورة الفاتحة"),
    (2, 255, 255, 1, "آية الكرسي"),
    (2, 285, 286, 1, "خاتمة سورة البقرة"),
    (7, 117, 122, 1, "الأعراف ١١٧–١٢٢"),
    (10, 79, 82, 1, "يونس ٧٩–٨٢"),
    (20, 65, 70, 1, "طه ٦٥–٧٠"),
    (37, 1, 10, 1, "الصافات ١–١٠"),
    (109, 1, 6, 1, "سورة الكافرون"),
    (112, 1, 4, 3, "سورة الإخلاص"),
    (113, 1, 5, 3, "سورة الفلق"),
    (114, 1, 6, 3, "سورة الناس"),
    (2, 137, 138, 1, "البقرة ١٣٧–١٣٨"),
    (2, 155, 157, 1, "البقرة ١٥٥–١٥٧"),
    (10, 57, 58, 1, "يونس ٥٧–٥٨"),
    (17, 82, 82, 1, "الإسراء ٨٢"),
    (41, 44, 44, 1, "فصلت ٤٤"),
    (59, 21, 24, 1, "الحشر ٢١–٢٤"),
    (21, 83, 88, 1, "الأنبياء ٨٣–٨٨"),
]

# Chapter 27 serves both morning and evening. The site's own text marks this item as said in the
# evening («ثلاثَ مرَّاتٍ إذا أمسى»), so it is left out of the morning list.
EVENING_ONLY = {97}

# The downloaded API snapshot incorrectly marks H83 («حسبي الله لا إله إلا هو...»)
# with 1 repeat. The government Hisn al-Muslim text in chapter 27 says 7 times.
# Keep the raw checksummed snapshot untouched and explicitly document the correction.
# Both morning and evening use the same reviewed wording and seven repetitions.
# Evidence: https://risala.prh.gov.sa/ar/content/51
REPEAT_OVERRIDES = {("morning", 83): 7, ("evening", 83): 7,
    # D196: the item's own words say «(سبع مرات)», but the snapshot gives 1.
    ("ruqyah_visit", 148): 7,
}
# Owner decision D65 (2026-11-19): in the morning and evening adhkar, al-Ikhlas, al-Falaq and
# an-Nas are three dhikr pages, each read three times as the item says, instead of one page.
# Each page is «بسم الله الرحمن الرحيم», its surah from the official text, and the item's own
# closing note; ids are «<CATEGORY>_H76_<surah>». The sleep item (read all three, then wipe) and
# the after-prayer item stay whole, because there the three surahs are one act.
SPLIT_BY_SURAH = {("morning", 76), ("evening", 76)}
# Owner decision D66 (2026-11-19): tasbih, tahmid and takbir are always separate dhikr pages, each
# with its own count, never one 100-step page. Each phrase is the source's own words (the joining
# «وَ» dropped) and must appear in the item's text; ids are «<CATEGORY>_H<item>_<n>».
TAHLIL = "لاَ إِلَهَ إِلاَّ اللَّهُ وَحْدَهُ لاَ شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ"
SAFA_MARWA = (TAHLIL + "، لاَ إِلَهَ إِلاَّ اللَّهُ وَحْدَهُ، أَنْجَزَ وَعْدَهُ، وَنَصَرَ عَبْدَهُ، وَهَزَمَ الْأَحْزَابَ وَحْدَهُ")
SPLIT_PHRASES = {
    ("after_prayer", 69): [("التسبيح", "سُبْحَانَ اللَّهِ", 33), ("التحميد", "الْحَمْدُ لِلَّهِ", 33),
                           ("التكبير", "اللَّهُ أَكْبَرُ", 33), ("التهليل", TAHLIL, 1)],
    ("sleep", 106): [("التسبيح", "سُبْحَانَ اللَّهِ", 33), ("التحميد", "الْحَمْدُ لِلَّهِ", 33),
                     ("التكبير", "اللَّهُ أَكْبَرُ", 34)],
    # D193: «بسم الله» three times, then «أعوذ بالله وقدرته…» seven times, as the item says, with
    # the hand on the place of the pain (said in the title, since the page shows only the words).
    ("pain", 243): [("على موضع الألم: بسم الله", "بِسْمِ اللَّهِ", 3),
                    ("على موضع الألم: أعوذ بالله وقدرته", "أَعُوذُ بِاللَّهِ وَقُدْرَتِهِ مِنْ شَرِّ مَا أَجِدُ وَأُحَاذِرُ", 7)],
    # D196: the same two parts in «الرقية الشرعية».
    ("ruqyah_pain", 243): [("على موضع الألم: بسم الله", "بِسْمِ اللَّهِ", 3),
                           ("على موضع الألم: أعوذ بالله وقدرته", "أَعُوذُ بِاللَّهِ وَقُدْرَتِهِ مِنْ شَرِّ مَا أَجِدُ وَأُحَاذِرُ", 7)],
    # D195: the hawqala itself, without the hadith's narration around it.
    ("sick_hawqala", 260): [("الحوقلة", "لاَ حَوْلَ وَلاَ قُوَّةَ إِلاَّ بِاللَّهِ", 1)],
    # D254: what is said on as-Safa and on al-Marwah, without the hadith's narration around it. Three
    # times, as the item's own words say («قَالَ مِثْلَ هَذَا ثَلاَثَ مَرَّاتٍ»); the snapshot gives 1.
    ("hajj_safa_marwa", 236): [("دعاء الوقوف على الصفا والمروة", SAFA_MARWA, 3)],
    # D254: the words themselves, without «خير الدعاء دعاء يوم عرفة…» before them.
    ("hajj_arafah", 237): [("الدعاء يوم عرفة", TAHLIL, 1)],
}
# D254: items whose whole text is the words to say inside the source's «((…)).». Only those marks
# are dropped, so the page shows the words alone; an item with anything else around them stops the
# build. H235 is a verse (Al-Baqarah 201 from «رَبَّنَا»), which leaves the verse reference alone.
WORDS_ONLY = {("market", 209), ("hajj_talbiyah", 233), ("hajj_corners", 235)}
WORDS_ONLY_FROM_WORD = {235: (2, 201, 4, "ربنا")}

# D232: diacritic errors in the snapshot's own text, corrected on import (the raw checksummed
# snapshot stays as downloaded). «نَبَيِّنَا» in the salawat of the morning and evening adhkar
# (Hisn 98) must be «نَبِيِّنَا»; the hisnmuslim.com text itself has the error.
# D254: «لاِ يَمُوتُ» in the dua of entering the market (Hisn 209) must be «لاَ يَمُوتُ»; it is the only
# «لاِ» in the whole mirror, which writes the word «لاَ» everywhere else.
TEXT_FIXES = {"\u0646\u064e\u0628\u064e\u064a\u0651\u0650\u0646\u064e\u0627": "\u0646\u064e\u0628\u0650\u064a\u0651\u0650\u0646\u064e\u0627",  # نَبَيِّنَا → نَبِيِّنَا, letters as the snapshot orders them
              "\u0644\u0627\u0650 \u064a\u064e\u0645\u064f\u0648\u062a\u064f": "\u0644\u0627\u064e \u064a\u064e\u0645\u064f\u0648\u062a\u064f"}  # لاِ يَمُوتُ → لاَ يَمُوتُ

# ﴿…﴾ passages that are not recited verses and therefore stay as the site's words.
QURAN_KEPT_AS_TEXT = {
    (110, "الم"): "surah name reference («يقرأ الم تنزيل السجدة»), not a recited passage",
    # D254: the opening words of Al-Baqarah 158 inside the hadith's narration, not a whole verse. They
    # are never stored: of this item only the SPLIT_PHRASES words go in the dataset.
    (236, "\u0625\u0650\u0646\u0651\u064e \u0627\u0644\u0635\u0651\u064e\u0641\u064e\u0627 \u0648\u064e\u0627\u0644\u0652\u0645\u064e\u0631\u0652\u0648\u064e\u0629\u064e \u0645\u0650\u0646\u0652 \u0634\u064e\u0639\u064e\u0622\u0626\u0650\u0631\u0650 \u0627\u0644\u0644\u0651\u064e\u0647\u0650"):  # إن الصفا والمروة من شعائر الله, marks as the mirror orders them
        "part of a verse quoted in the narration; not stored",
}

DIACRITICS = re.compile("[ؐ-ًؚ-ٰٟۖ-ۭـ]")


def norm(text: str) -> str:
    """Letters only, for comparison: no diacritics, no hamza or alef, unified ta marbuta/ya."""
    t = DIACRITICS.sub("", text)
    for src, dst in (("أ", "ا"), ("إ", "ا"), ("آ", "ا"), ("ٱ", "ا"), ("ى", "ي"), ("ة", "ه"),
                     ("ؤ", ""), ("ئ", ""), ("ء", ""), ("ا", "")):
        t = t.replace(src, dst)
    return re.sub(r"[^ء-ي]", "", t)


def load_quran():
    con = sqlite3.connect(QURAN_DB)
    rows = con.execute("select sura, aya, imlaei, uthmani, sura_name_ar from verse order by sura, aya").fetchall()
    surahs: dict[int, list[tuple[int, str, list[str]]]] = {}
    names: dict[int, str] = {}
    for sura, aya, imlaei, uthmani, name in rows:
        words = imlaei.split()
        # The Uthmani line is the same words plus the end-of-verse mark, so word N is the same word
        # in both; checked here because a passage may start mid-verse (fromWord).
        aligned = len(uthmani.split()) == len(words) + 1
        surahs.setdefault(sura, []).append((aya, norm(imlaei), words if aligned else []))
        names[sura] = name
    return surahs, names


def match_passage(passage: str, surahs) -> list[tuple[int, int, int, int]]:
    """All (surah, from, to, fromWord) equal to the passage: whole verses, where the first verse may
    start at a word boundary (fromWord, 1-based; 1 = the whole verse). The last verse is always whole."""
    target = norm(passage.replace("*", " "))
    found = []
    for sura, verses in surahs.items():
        for i in range(len(verses)):
            words = verses[i][2]
            starts = [(1, verses[i][1])] + [(w + 1, norm(" ".join(words[w:]))) for w in range(1, len(words))]
            for from_word, first in starts:
                acc = first
                for j in range(i, len(verses)):
                    if j > i:
                        acc += verses[j][1]
                    if not acc or len(acc) > len(target) or not target.startswith(acc):
                        break
                    if acc == target:
                        found.append((sura, verses[i][0], verses[j][0], from_word))
                        break
    return found


def clean(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


def ar_digits(n: int) -> str:
    return str(n).translate(str.maketrans("0123456789", "٠١٢٣٤٥٦٧٨٩"))


def passage_title(ref, names) -> str:
    sura, a, b = ref["surah"], ref["fromAyah"], ref["toAyah"]
    if (sura, a, b) == (2, 255, 255):
        return "آية الكرسي"
    if (sura, a, b) == (2, 285, 286):
        return "خاتمة سورة البقرة"
    name = DIACRITICS.sub("", unicodedata.normalize("NFC", names[sura]))
    return f"سورة {name}" if a == 1 else f"{name} {ar_digits(a)}–{ar_digits(b)}"


def text_title(text: str) -> str:
    """First words of the recited part: inside the first ((…)) when the site marks one."""
    quoted = re.search(r"\(\((.*?)(\)\)|$)", text, flags=re.S)
    words = re.sub(r"\([^()]*\)|[()\[\]«»:.،,؛]", " ", DIACRITICS.sub("", quoted.group(1) if quoted else text)).split()
    if not words:  # the whole text is one (…) group: keep its words
        words = re.sub(r"[()\[\]«»:.،,؛]", " ", DIACRITICS.sub("", text)).split()
    return " ".join(words[:6]) + ("…" if len(words) > 6 else "")


def segments_for(item, surahs, problems):
    parts = re.split(r"﴿(.*?)﴾", item["ARABIC_TEXT"], flags=re.S)
    segments = []
    for index, part in enumerate(parts):
        if index % 2 == 0:
            text = clean(part)
            for wrong, right in TEXT_FIXES.items():
                text = text.replace(wrong, right)
            if text:
                segments.append({"text": text})
            continue
        key = (item["ID"], clean(part))
        if key in QURAN_KEPT_AS_TEXT:
            segments.append({"text": "﴿" + clean(part) + "﴾"})
            continue
        matches = match_passage(part, surahs)
        if len(matches) != 1:
            problems.append(f"item {item['ID']}: passage {clean(part)[:40]}… matched {matches}")
            continue
        sura, a, b, from_word = matches[0]
        ref = {"surah": sura, "fromAyah": a, "toAyah": b}
        if from_word > 1:
            ref["fromWord"] = from_word
        segments.append({"quran": ref})
    # Merge neighbouring text pieces created by the split.
    merged = []
    for seg in segments:
        if merged and "text" in seg and "text" in merged[-1]:
            merged[-1]["text"] = clean(merged[-1]["text"] + " " + seg["text"])
        else:
            merged.append(seg)
    return merged


def words_only(cat_id: str, item, segments, problems) -> list[dict]:
    """D254: the segments of an item that is nothing but «((words)).», without those marks."""
    flat = "".join(s["text"] if "text" in s else "\0" for s in segments)
    if not (flat.startswith("((") and flat.endswith(")).")
            and not any(mark in flat[2:-3] for mark in ("((", "))"))):
        problems.append(f"{cat_id} {item['ID']}: the item is not one «((…)).» alone")
        return []
    kept = []
    for seg in segments:
        if "quran" in seg:
            sura, aya, word, expected = WORDS_ONLY_FROM_WORD.get(int(item["ID"]), (0, 0, 0, ""))
            ref = seg["quran"]
            if (ref["surah"], ref["fromAyah"], ref["toAyah"], ref.get("fromWord", 1)) != (sura, aya, aya, word):
                problems.append(f"{cat_id} {item['ID']}: unexpected passage {ref}")
                return []
            checked_from_word(sura, aya, word, expected)
            kept.append(seg)
            continue
        text = seg["text"].replace("((", "").replace(")).", "").strip()
        if text:
            kept.append({"text": text})
    return kept


def source_phrase(source: str, phrase: str) -> str | None:
    """The source's own spelling of `phrase` (same words; mark order and edge punctuation ignored)."""
    def key(word: str) -> str:
        return unicodedata.normalize("NFD", word.strip("()،,.")).replace("\u200f", "")
    words = source.split()
    want = [key(w) for w in phrase.split()]
    for start in range(len(words) - len(want) + 1):
        window = words[start:start + len(want)]
        # The joining «وَ» before a phrase is not part of it («وَالْحَمْدُ لِلَّهِ» → «الْحَمْدُ لِلَّهِ»).
        first = window[0].removeprefix("\u0648\u064e")
        if [key(w) for w in [first] + window[1:]] == want:
            return " ".join([first] + window[1:]).strip("()،,. ")
    return None


def approval(cat_id) -> dict:
    if cat_id in D196_CATEGORIES:
        return {"textStatus": "approved", "repeatStatus": "approved", "reviewer": D196_REVIEWER, "reviewDate": D193_DATE}
    if cat_id in D195_CATEGORIES:
        return {"textStatus": "approved", "repeatStatus": "approved", "reviewer": D195_REVIEWER, "reviewDate": D193_DATE}
    if cat_id in GOV_DUAS:
        return {"textStatus": "approved", "repeatStatus": "approved", "reviewer": D255_REVIEWER, "reviewDate": D255_DATE}
    if cat_id in D254_CATEGORIES:
        return {"textStatus": "approved", "repeatStatus": "approved", "reviewer": D254_REVIEWER, "reviewDate": D254_DATE}
    new = cat_id in D193_CATEGORIES
    return {"textStatus": "approved", "repeatStatus": "approved",
            "reviewer": D193_REVIEWER if new else REVIEWER, "reviewDate": D193_DATE if new else REVIEW_DATE}


def checked_from_word(sura: int, aya: int, word: int, expected: str) -> int:
    """A passage that starts mid-verse: word `word` (1-based, without a leading ۞ mark) must be
    `expected`, and the Uthmani line must hold the same words, so the app drops the same ones."""
    con = sqlite3.connect(QURAN_DB)
    imlaei, uthmani = con.execute("select imlaei, uthmani from verse where sura=? and aya=?", (sura, aya)).fetchone()
    words = imlaei.split()
    shown = [w for w in uthmani.split() if w != "\u06de"]
    if len(shown) != len(words) + 1 or norm(words[word - 1]) != norm(expected):
        raise SystemExit(f"FAIL: {sura}:{aya} word {word} is not «{expected}» in both texts")
    return word


def quran_entries(cat_id: str, passages, note: str, from_word: dict | None = None) -> list[dict]:
    """D193: verses as verse references only, shown from the official KFGQPC text."""
    made = []
    for sura, a, b, times, title in passages:
        ref = {"surah": sura, "fromAyah": a, "toAyah": b}
        if from_word and (sura, a) in from_word:
            ref["fromWord"] = checked_from_word(sura, a, *from_word[(sura, a)])
        whole = sura in WHOLE_SURAHS and a == 1
        made.append({
            "id": f"{cat_id.upper()}_{sura}_{a}",
            "categoryId": cat_id,
            "titleAr": title,
            "bodyAr": None,
            "quranRef": None,
            "segments": ([{"text": "بسم الله الرحمن الرحيم"}] if whole else []) + [{"quran": ref}],
            "repeatCount": times,
            "source": {
                "work": "القرآن الكريم",
                "author": "مصحف المدينة النبوية — مجمع الملك فهد لطباعة المصحف الشريف (KFGQPC)",
                "chapterNumber": 0,
                "governmentReference": KFGQPC,
                "secondaryGovernmentReference": KFGQPC_DOWNLOAD,
                "onlineSource": None,
                "onlineItemId": None,
            },
            "review": approval(cat_id),
            "rights": {"status": "cleared_for_app_distribution", "evidenceUrl": KFGQPC},
            "notes": f"{note} — verse reference only, shown from the bundled KFGQPC text (owner decision D193)",
            "publishApproved": True,
        })
    return made


def mirror_chapters(manifest_ok: list[str]) -> dict[int, dict]:
    """D193: chapters missing from the API snapshot, in the API's own shape, from the mirror.

    The mirror is used only if it is identical to every chapter of the API snapshot, and if its
    chapter order rebuilds the API's global item numbers for every snapshot chapter."""
    manifest = json.loads((MIRROR / "MANIFEST.json").read_text(encoding="utf-8"))
    for name, digest in manifest["sha256"].items():
        if hashlib.sha256((MIRROR / name).read_bytes()).hexdigest() != digest:
            manifest_ok.append(f"checksum {name}")
            return {}
    mirror = json.loads((MIRROR / "adhkar.json").read_text(encoding="utf-8-sig"))
    index = next(iter(json.loads((SNAPSHOT / "husn_ar.json").read_text(encoding="utf-8-sig")).values()))
    if [c["category"].strip() for c in mirror] != [c["TITLE"].strip() for c in index]:
        manifest_ok.append("mirror chapter order differs from the API index")
        return {}
    by_chapter = {c["ID"]: m for c, m in zip(index, mirror)}
    first, n = {}, 1
    for chapter in sorted(by_chapter):
        first[chapter] = n
        n += len(by_chapter[chapter]["array"])
    chapters = {}
    for chapter in sorted(by_chapter):
        items = [{"ID": first[chapter] + i, "ARABIC_TEXT": x["text"], "REPEAT": x["count"]}
                 for i, x in enumerate(by_chapter[chapter]["array"])]
        snap = SNAPSHOT / f"{chapter}.json"
        if snap.exists():
            api = next(iter(json.loads(snap.read_text(encoding="utf-8-sig")).values()))
            same = len(api) == len(items) and all(
                int(a["ID"]) == b["ID"] and clean(a["ARABIC_TEXT"]) == clean(b["ARABIC_TEXT"])
                and int(a["REPEAT"]) == int(b["REPEAT"]) for a, b in zip(api, items))
            if not same:
                manifest_ok.append(f"mirror differs from the API snapshot in chapter {chapter}")
                return {}
        chapters[chapter] = {by_chapter[chapter]["category"].strip(): items}
    return {c: chapters[c] for c in MIRROR_CHAPTERS}


def entry(cat_id, key, title, segments, item, chapter, chapter_title) -> dict:
    split = key != str(item["ID"])
    return {
        "id": f"{cat_id.upper()}_H{key}",
        "categoryId": cat_id,
        "titleAr": title,
        "bodyAr": None,
        "quranRef": None,
        "segments": segments,
        "repeatCount": REPEAT_OVERRIDES.get((cat_id, int(item["ID"])), int(item["REPEAT"])),
        "source": {
            "work": "حصن المسلم من أذكار الكتاب والسنة",
            "author": "سعيد بن علي بن وهف القحطاني",
            "chapterNumber": chapter,
            "governmentReference": RISALA,
            "secondaryGovernmentReference": MOIA,
            "onlineSource": f"{SITE}/i/ar/{chapter}",
            "onlineItemId": item["ID"],
        },
        "review": approval(cat_id),
        "rights": {"status": "cleared_for_app_distribution", "evidenceUrl": EVIDENCE_URL},
        "notes": f"{chapter_title} — hisnmuslim.com item {item['ID']}"
                 + (" (mirror snapshot, owner decision D193)" if cat_id in D193_CATEGORIES else "")
                 + (" (owner decision D195)" if cat_id in D195_CATEGORIES else "")
                 + (" (owner decision D196)" if cat_id in D196_CATEGORIES else "")
                 + (" (mirror snapshot, owner decision D254)" if cat_id in D254_CATEGORIES else "")
                 + (" (one part of the item, owner decisions D65/D66)" if split else ""),
        "publishApproved": True,
    }


def riyad_entry(cat_id: str, title: str, number: int) -> dict:
    """D196: a prophetic ruqyah that Hisn al-Muslim does not have, from Riyad al-Salihin as Ibn Baz's
    site gives it. The words must stand in the hadith's text as fetched; the page's checksum is kept."""
    manifest = json.loads((RIYAD / "MANIFEST.json").read_text(encoding="utf-8"))
    raw = (RIYAD / "riyad.json").read_bytes()
    if hashlib.sha256(raw).hexdigest() != manifest["sha256"]["riyad.json"]:
        raise SystemExit("FAIL checksum binbaz_riyad/riyad.json")
    h = next(x for x in json.loads(raw)["hadiths"] if x["hadith"] == number)
    if h["dhikr"] not in h["narration"]:
        raise SystemExit(f"FAIL: Riyad {number}: the words are not in the hadith's text")
    return {
        "id": f"{cat_id.upper()}_R{number}",
        "categoryId": cat_id,
        "titleAr": title,
        "bodyAr": None,
        "quranRef": None,
        "segments": [{"text": h["dhikr"]}],
        "repeatCount": 1,
        "source": {
            "work": "رياض الصالحين، باب ما يدعى به للمريض (" + h["grading"] + ")",
            "author": "يحيى بن شرف النووي — شرح الشيخ عبدالعزيز بن باز",
            "chapterNumber": 0,
            "governmentReference": "https://binbaz.org.sa",
            "secondaryGovernmentReference": h["url"],
            "onlineSource": h["url"],
            "onlineItemId": number,
        },
        "review": approval(cat_id),
        "rights": {"status": "cleared_for_app_distribution", "evidenceUrl": h["url"]},
        "notes": f"Riyad al-Salihin {number}, from binbaz.org.sa (page sha256 {h['pageSha256'][:12]}…) (owner decision D196)",
        "publishApproved": True,
    }


def gov_entries(cat_id: str) -> list[dict]:
    """D255: duas cut out of the stored official pages. Each must be one whole paragraph of its page,
    between the lead-in and the ending given in GOV_DUAS; the pages' checksums are kept."""
    manifest = json.loads((GOV / "MANIFEST.json").read_text(encoding="utf-8"))
    made = []
    for key, name, title, before, after in GOV_DUAS[cat_id]:
        raw = (GOV / name).read_bytes()
        if hashlib.sha256(raw).hexdigest() != manifest["sha256"][name]:
            raise SystemExit(f"FAIL checksum gov_hajj_umrah/{name}")
        page, text = manifest["pages"][name], raw.decode("utf-8")
        if not all(page[field] in text for field in ("site", "publisher", "title")):
            raise SystemExit(f"FAIL: {name}: the page does not name its site, publisher and title as the manifest does")
        paragraphs = [html.unescape(p) for p in re.findall(r"<p\b[^>]*>(.*?)</p>", text, flags=re.S)]
        found = [p[len(before):len(p) - len(after)] for p in paragraphs
                 if p.startswith(before) and p.endswith(after) and len(p) > len(before) + len(after)]
        if len(found) != 1 or re.search(r"[<>«»\"\n]", found[0]) or found[0] != found[0].strip():
            raise SystemExit(f"FAIL: {name}: «{before}» does not mark exactly one clean dua: {found}")
        attribution = after.strip(" .\"»")
        made.append({
            "id": f"{cat_id.upper()}_{key}",
            "categoryId": cat_id,
            "titleAr": title,
            "bodyAr": None,
            "quranRef": None,
            "segments": [{"text": found[0]}],
            "repeatCount": 1,
            "source": {
                "work": f"{page['site']} — {page['title']}",
                "author": page["publisher"],
                "chapterNumber": 0,
                "governmentReference": page["home"],
                "secondaryGovernmentReference": page["url"],
                "onlineSource": page["url"],
                "onlineItemId": None,
            },
            "review": approval(cat_id),
            "rights": {"status": "cleared_for_app_distribution", "evidenceUrl": page["url"]},
            "notes": f"{page['site']} ({page['publisher']}), page fetched {manifest['fetchedOn']} (sha256 {manifest['sha256'][name][:12]}…), "
                     f"the paragraph «{before.strip(' «:•' + chr(34))}»"
                     + (f"; the page adds «{attribution}», which the app does not show" if attribution else "")
                     + " (owner decision D255)",
            "publishApproved": True,
        })
    return made


def main() -> int:
    manifest = json.loads((SNAPSHOT / "MANIFEST.json").read_text(encoding="utf-8"))
    for name, digest in manifest["sha256"].items():
        actual = hashlib.sha256((SNAPSHOT / name).read_bytes()).hexdigest()
        if actual != digest:
            print(f"FAIL checksum {name}")
            return 1
    surahs, names = load_quran()
    problems: list[str] = []
    mirror_problems: list[str] = []
    mirrored = mirror_chapters(mirror_problems)
    if mirror_problems:
        print("FAIL mirror: " + "; ".join(mirror_problems))
        return 1
    entries = []
    for cat_id, cat_title, chapter, _ in CATEGORIES:
        if cat_id in RIYAD_CATEGORIES:
            entries.append(riyad_entry(cat_id, cat_title, RIYAD_CATEGORIES[cat_id]))
            continue
        if cat_id in GOV_DUAS:
            entries.extend(gov_entries(cat_id))
            continue
        if cat_id == "ruqyah_quran":
            entries.extend(quran_entries(cat_id, RUQYAH_QURAN, "آيات الرقية"))
            continue
        if cat_id == "sick_quran":
            entries.extend(quran_entries(cat_id, SICK_QURAN, "دعاء أيوب", SICK_FROM_WORD))
            continue
        if chapter in MIRROR_CHAPTERS:
            raw = mirrored[chapter]
        else:
            raw = json.loads((SNAPSHOT / f"{chapter}.json").read_text(encoding="utf-8-sig"))
        chapter_title, items = next(iter(raw.items()))
        for item in items:
            if cat_id == "morning" and item["ID"] in EVENING_ONLY:
                continue
            if cat_id in ONLY_ITEMS and int(item["ID"]) not in ONLY_ITEMS[cat_id]:
                continue
            segments = segments_for(item, surahs, problems)
            refs = [s["quran"] for s in segments if "quran" in s]
            if (cat_id, int(item["ID"])) in SPLIT_PHRASES:
                source = " ".join(s.get("text", "") for s in segments)
                for n, (title, phrase, count) in enumerate(SPLIT_PHRASES[(cat_id, int(item["ID"]))], 1):
                    found = source_phrase(source, phrase)
                    if found is None:
                        problems.append(f"{cat_id} {item['ID']}: «{phrase}» is not in the source text")
                        continue
                    made = entry(cat_id, f"{item['ID']}_{n}", title, [{"text": found}], item, chapter, chapter_title)
                    made["repeatCount"] = count
                    entries.append(made)
                continue
            if (cat_id, int(item["ID"])) in WORDS_ONLY:
                words = words_only(cat_id, item, segments, problems)
                if words and len(items) == 1:  # named by its chapter, like every one-dhikr chapter
                    entries.append(entry(cat_id, str(item["ID"]), cat_title, words, item, chapter, chapter_title))
                continue
            if (cat_id, int(item["ID"])) in SPLIT_BY_SURAH:
                closing = segments[-1] if "text" in segments[-1] else None
                for ref in refs:
                    part = [{"text": "بسم الله الرحمن الرحيم"}, {"quran": ref}] + ([closing] if closing else [])
                    entries.append(entry(cat_id, f"{item['ID']}_{ref['surah']}", passage_title(ref, names),
                                         part, item, chapter, chapter_title))
                continue
            if refs:
                title = " و".join(passage_title(r, names) for r in refs)
            elif len(items) == 1:  # a one-dhikr chapter is named by the chapter
                title = cat_title
            else:
                title = text_title(item["ARABIC_TEXT"])
            entries.append(entry(cat_id, str(item["ID"]), title, segments, item, chapter, chapter_title))
    if problems:
        print("FAIL: Quran passages that are not whole official verses:\n  " + "\n  ".join(problems))
        return 1
    dataset = {
        "schemaVersion": 2,
        "datasetId": f"waqar-hisnmuslim-ar-{manifest['fetchedOn']}",
        "generatedOn": REVIEW_DATE,
        "language": "ar",
        "publicationStatus": "OWNER_APPROVED_D16",
        "primaryGovernmentSource": RISALA,
        "secondaryGovernmentSource": MOIA,
        "limitations": ("Text from the hisnmuslim.com public API snapshot of "
                        f"{manifest['fetchedOn']}; approved for publication by the app owner (D16). "
                        "No word-by-word scholarly proofreading is recorded and the site states no "
                        "written licence. Quran passages are shown from the bundled KFGQPC text. "
                        "Chapters 48, 53 and 124 (owner decision D193) come from a checksummed public "
                        "mirror of the same data, verified identical to the API snapshot; so do "
                        "chapters 98, 115, 117, 118 and 119 (owner decision D254). Six duas of tawaf, Zamzam "
                        "and sa'i (owner decision D255) are the words of two official Saudi pages, "
                        "services.prh.gov.sa and nusuk.sa, kept as downloaded with their checksums."),
        "categories": [{"id": c, "titleAr": t, "hisnChapterNumber": n, "resetBucket": b}
                       for c, t, n, b in CATEGORIES],
        "entries": entries,
    }
    body = json.dumps(dataset, ensure_ascii=False, indent=1) + "\n"
    release = json.dumps({"schemaVersion": 2, "status": "owner_approved_D16",
                          "entries": [e["id"] for e in entries]}, ensure_ascii=False, indent=1) + "\n"
    if "--check" in sys.argv:
        stale = [str(p) for p in OUTPUTS if p.read_text(encoding="utf-8") != body]
        if RELEASE.read_text(encoding="utf-8") != release:
            stale.append(str(RELEASE))
        if stale:
            print("FAIL: regenerate, outdated: " + ", ".join(stale))
            return 1
    else:
        for path in OUTPUTS:
            path.write_text(body, encoding="utf-8")
        RELEASE.write_text(release, encoding="utf-8")
    quran = sum(1 for e in entries for s in e["segments"] if "quran" in s)
    print(f"PASS: {len(entries)} adhkar in {len(CATEGORIES)} categories, {quran} Quran passages "
          f"from the official text, snapshot {manifest['fetchedOn']} checksums verified")
    return 0


if __name__ == "__main__":
    sys.exit(main())
