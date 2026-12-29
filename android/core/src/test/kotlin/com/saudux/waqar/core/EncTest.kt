package com.saudux.waqar.core

import java.io.ByteArrayOutputStream
import java.security.MessageDigest
import java.util.zip.GZIPOutputStream
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** D281: the list, the files, their checks, and the words of the new languages. */
class EncTest {
    @AfterTest fun backToArabic() { Words.use(Language.ARABIC); Words.usePanelWords(emptyMap()) }

    private fun zip(text: String) = ByteArrayOutputStream().also { GZIPOutputStream(it).use { z -> z.write(text.toByteArray()) } }.toByteArray()
    private fun sha(data: ByteArray) = MessageDigest.getInstance("SHA-256").digest(data).joinToString("") { "%02x".format(it) }
    private fun item(data: ByteArray, sha: String = sha(data), bytes: Long = data.size.toLong()) = EncItem("a", "ur", version = "1.0", file = "meanings/a-1.0.json.gz", bytes = bytes, sha256 = sha)

    @Test fun onlyTheExactFileIsOpened() {
        val data = zip("""{"x":"نص"}""")
        assertEquals("""{"x":"نص"}""", Enc.open(item(data), data).decodeToString())
        assertTrue(runCatching { Enc.open(item(data, sha = "0".repeat(64)), data) }.isFailure)
        assertTrue(runCatching { Enc.open(item(data), data.copyOf(data.size - 3)) }.isFailure)
        assertTrue(runCatching { Enc.open(item(data), data.also { it[12] = (it[12] + 1).toByte() }) }.isFailure)
    }

    private fun entry(id: String, language: String, more: String = "", file: String = "meanings/$id-1.json.gz") =
        """{"id":"$id","language":"$language","native":"n","english":"e","dir":"rtl","title":"t","version":"1","lastUpdate":5,"file":"$file","bytes":1400000,"sha256":"${"a".repeat(64)}"$more}"""

    @Test fun theListLeavesOutWhatIsNotSafe() {
        val index = EncIndex.parse("""{"format":1,"made":"2026-12-29","new":[],"meanings":[${entry("x", "ur")},${entry("y", "ur", ""","default":true""")},
            ${entry("z", "tr", file = "../z.json.gz")},${entry("w", "tr", file = "meanings/../../w.json.gz")},{"id":"half"}],"tafsirs":[${entry("t", "ar")}]}""")!!
        assertEquals(listOf("x", "y"), index.items(EncKind.MEANINGS).map { it.id })
        assertEquals("y", index.ofLanguage(EncKind.MEANINGS, "ur")!!.id)
        assertNull(index.ofLanguage(EncKind.MEANINGS, "tr"))
        assertTrue(index.items(EncKind.TAFSIRS).isEmpty(), "a tafsir's file is in its own folder")
        assertEquals("1.4", index.item(EncKind.MEANINGS, "x")!!.megabytes)
        assertNull(EncIndex.parse("""{"format":2,"meanings":[]}""")); assertNull(EncIndex.parse("<html>"))
    }

    @Test fun versionsAreComparedByTheirNumbers() {
        assertTrue(Enc.isNewer("1.0.10", "1.0.9")); assertTrue(Enc.isNewer("2026-12-30", "2026-12-29")); assertTrue(Enc.isNewer("1.1", "1"))
        assertFalse(Enc.isNewer("1.0", "1.0")); assertFalse(Enc.isNewer("1.0.9", "1.0.10")); assertFalse(Enc.isNewer("1.0", "1"))
    }

    @Test fun adhkarHaveTheirBookOrTheirVerses() {
        val all = AdhkarMeanings.parse("""{"language":"fr","dir":"ltr","books":[{"id":1,"title":"La citadelle","version":"1.2","source":"IslamHouse.com","url":"https://islamhouse.com/fr/books/1/"},{"id":2,"title":"Autre","version":"","source":"IslamHouse.com","url":""}],
            "items":{"A":{"text":"Gloire","book":0},"B":{"quran":"2:285-286"},"M":{"text":"Matin","book":1,"notes":["Le soir","Et"]},"P":{"quran":"112:1-4,113:1-5,114:1-6"},"C":{"quran":"112:1"},"D":{"text":"sans livre","book":7},"E":{"quran":"200:1"},"F":{"text":""}}}""")
        assertEquals(DhikrMeaning.Published("Gloire", EncCredit("La citadelle · v1.2 · Source: IslamHouse.com", "https://islamhouse.com/fr/books/1/")), all.meaning("A"))
        assertEquals(DhikrMeaning.Quran(listOf(VerseKey(2, 285), VerseKey(2, 286))), all.meaning("B"))
        assertEquals(DhikrMeaning.Quran(listOf(VerseKey(112, 1))), all.meaning("C"))
        assertEquals(DhikrMeaning.Published("Matin", EncCredit("Autre · Source: IslamHouse.com", null), listOf("Le soir", "Et")), all.meaning("M"))
        assertEquals(15, (all.meaning("P") as DhikrMeaning.Quran).verses.size)
        for (none in listOf("D", "E", "F", "G")) assertNull(all.meaning(none), none)
    }

    @Test fun namesHaveTheirSource() {
        val names = NamesMeanings.parse("""{"language":"ur","dir":"rtl","source":"TerminologyEnc.com","url":"https://terminologyenc.com/ur/","version":"2026-12-29","items":{"1":{"name":"اللہ","meaning":"م"},"2":{"name":"","meaning":""}}}""")
        assertEquals(NameMeaning("اللہ", "م", EncCredit("Source: TerminologyEnc.com", "https://terminologyenc.com/ur/")), names.of(1))
        assertNull(names.of(2)); assertTrue(names.isRtl)
    }

    private fun tafsir(suras: String, more: String = "") = QuranMeanings.parse("""{"key":"k","language":"ar","title":"ت","version":"1","publisher":"م","source":"س","url":"https://a"$more,"suras":[$suras]}""")

    @Test fun oneTafsirOfSeveralVersesSaysWhichOnes() {
        val same = tafsir("""[["أ"],["ب"],["ب"],["ج"]]""")
        assertEquals(1..1, same.explained(VerseKey(1, 1))!!.ayahs)
        for (ayah in 2..3) assertEquals(Explained(2..3, Meaning("ب", "")), same.explained(VerseKey(1, ayah)))
        assertNull(same.explained(VerseKey(1, 5))); assertNull(same.explained(VerseKey(2, 1)))
        // By passages: a verse with no words of its own has its whole passage's.
        val passages = tafsir("""[["أ"],[""],["ج"],[""],["ب"],[""]]""", ""","passages":[[[1,3],[4,5]]]""")
        assertEquals(Explained(1..2, Meaning("أ", "")), passages.explained(VerseKey(1, 1)))
        // A translation's verses stay apart even when they are worded alike.
        val alike = QuranMeanings.parse("""{"language":"ru","version":"1","publisher":"p","source":"s","url":"u","suras":[[["x"],["x"]]]}""")
        assertEquals(1..1, alike.explained(VerseKey(1, 1))!!.ayahs)
        assertTrue(Language.plexHas("Al-Qur’an é ö كتاب پ")); assertFalse(Language.plexHas("Qur'ān"))
        assertEquals(Explained(1..3, Meaning("أ\nج", "")), passages.explained(VerseKey(1, 2)))
        assertEquals(Explained(4..5, Meaning("ب", "")), passages.explained(VerseKey(1, 4)))
        assertNull(passages.explained(VerseKey(1, 6)))
    }

    @Test fun theTafsirsAreCreditedInTheWordsOfThePermission() {
        assertEquals(listOf("التفسير الميسر · مجمع الملك فهد لطباعة المصحف الشريف", "تفسير السعدي · عبد الرحمن بن ناصر السعدي", "بيان معاني القرآن الكريم · المصدر: QuranEnc.com"), Tafsir.entries.map { it.credit })
        assertEquals("Le Saint Coran · v1.0.3 · Source: QuranEnc.com", Enc.credit("Le Saint Coran", "1.0.3", "QuranEnc.com"))
    }

    // The languages

    private val own get() = Language.OWN.associateBy { it.code }

    @Test fun elevenLanguagesBesideArabicAndTwoMoreFromTheRight() {
        assertEquals("ar en ur id tr fr bn hi fa ru es de", Language.OWN.joinToString(" ") { it.code })
        assertEquals(listOf("ar", "ur", "fa"), Language.OWN.filter { it.isRtl }.map { it.code })
        assertEquals(listOf("tr", "bn", "hi", "ru"), Language.OWN.map { it.code }.filterNot(Language::fitsPlex))
    }

    @Test fun aMissingWordIsInEnglishAndThenInArabic() {
        Words.use(own.getValue("tr"), mapOf("رجوع" to "Geri"), mapOf("رجوع" to "Back", "حذف" to "Delete", "surah.1" to "Al-Fatihah"))
        assertEquals(listOf("Geri", "Delete", "كلمة"), listOf(tr("رجوع"), tr("حذف"), tr("كلمة|شرح")))
        assertEquals("Al-Fatihah", Words.surah(1))
    }

    @Test fun placesMayStandInAnotherOrder() {
        Words.use(own.getValue("hi"), mapOf("{} من {}" to "{2} में से {1}", "{} و{}" to "{} और {}"))
        assertEquals("10 में से 3", tr("{} من {}", 3, 10)); assertEquals("3 और 10", tr("{} و{}", 3, 10))
        // Also in the owner's words from the panel.
        Words.usePanelWords(mapOf("hi" to mapOf("{} من {}" to "{2}/{1}")))
        assertEquals("10/3", tr("{} من {}", 3, 10))
    }

    @Test fun russianHasThreeFormsAfterANumber() {
        Words.use(own.getValue("ru"), mapOf("آية" to "аят", "آيات" to "аятов", "آيات|few" to "аята", "صفحة" to "страница", "صفحات" to "стр."))
        val said = listOf(0, 1, 2, 4, 5, 11, 12, 14, 21, 22, 25, 101, 111, 112, 122).map(Arabic::ayahs)
        assertEquals("0 аятов,1 аят,2 аята,4 аята,5 аятов,11 аятов,12 аятов,14 аятов,21 аят,22 аята,25 аятов,101 аят,111 аятов,112 аятов,122 аята", said.joinToString(","))
        assertEquals("3 стр.", Arabic.pages(3), "without a form of its own")
        assertEquals("3 стр.", "3 " + Arabic.unit(3, "صفحة", "صفحات"))
    }

    @Test fun nothingIsSingularInFrench() {
        Words.use(own.getValue("fr"), mapOf("آية" to "verset", "آيات" to "versets"))
        assertEquals(listOf("0 verset", "1 verset", "2 versets"), (0..2).map(Arabic::ayahs))
        Words.use(own.getValue("de"), mapOf("آية" to "Vers", "آيات" to "Verse"))
        assertEquals(listOf("0 Verse", "1 Vers", "21 Verse"), listOf(0, 1, 21).map(Arabic::ayahs))
    }

    @Test fun daysAndMonthsAreShortenedAsEachLanguageDoes() {
        val thursday = HijriDay(java.time.LocalDate.of(2026, 11, 19))
        fun short(code: String): String { Words.use(own.getValue(code), if (code == "ru") mapOf("نوفمبر" to "ноября") else emptyMap()); return thursday.shortWeekday }
        assertEquals("Thu", short("en")); assertEquals("чт", short("ru")); assertEquals("Do", short("de").removeSuffix(".")); assertEquals("Per", short("tr"))
        assertEquals("गुरु", short("hi").removeSuffix("॰")); assertEquals("ноябрь 2026", run { short("ru"); thursday.gregorianMonthYear })
        fun dates(code: String): List<String> { short(code); return listOf(thursday.gregorianMonthYear, thursday.gregorianDayMonth) }
        assertEquals(listOf("ноябрь 2026", "19 ноября"), dates("ru")); assertEquals(listOf("November 2026", "19. November"), dates("de"))
        assertEquals(listOf("noviembre 2026", "19 de noviembre"), dates("es")); assertEquals("19 novembre", dates("fr")[1]); assertEquals("19 Kasım", dates("tr")[1])
        for (language in Language.OWN - Language.ARABIC) assertTrue(dates(language.code)[1].let { "19" in it && "2026" !in it && it.length > 4 }, language.code + dates(language.code))
        assertTrue(run { short("ru"); thursday.gregorianDate }.startsWith("19 ноября 2026"))
        assertEquals("S M T W T F S", run { short("en"); HijriCalendar.weekdayLetters.joinToString(" ") })
        for (language in Language.OWN) { short(language.code); assertEquals(7, HijriCalendar.weekdayLetters.size); assertTrue(HijriCalendar.weekdayLetters.all { it.isNotBlank() }) }
        Words.use(Language.ARABIC); assertEquals("خميس", thursday.shortWeekday)
    }

    @Test fun aTextKnowsItsSide() {
        assertTrue(tafsir("""[["کتاب"]]""").isRtl); assertFalse(tafsir("""[["Book (كتاب) of the"]]""").isRtl)
        assertNotNull(tafsir("""[["x"]]""").credit)
    }
}
