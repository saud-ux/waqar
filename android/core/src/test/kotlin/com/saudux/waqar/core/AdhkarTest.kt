package com.saudux.waqar.core

import java.text.Normalizer
import java.time.Instant
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** The iPhone AdhkarCatalogTests, on the same bundled file. */
class AdhkarTest {
    private val catalog = Bundled.adhkar
    /** Swift compares text by meaning, whatever the order of the marks on a letter; so do these checks. */
    private fun same(text: String) = Normalizer.normalize(text, Normalizer.Form.NFC)
    private fun String.has(words: String) = same(words) in same(this)

    private fun item(id: String) = catalog.entries.single { it.id == id }
    private fun AdhkarItem.quran() = segments.orEmpty().mapNotNull { it.quran }
    private fun AdhkarItem.texts() = segments.orEmpty().mapNotNull { it.text }
    private fun released(section: AdhkarSection, quran: Boolean = true) = catalog.released(section, quran)
    private fun said(id: String, section: AdhkarSection) = DhikrPresentation.recitation(item(id).texts().first(), id, section)

    @Test fun theFileIsSoundAndComplete() {
        assertEquals(emptyList(), catalog.errors()); assertEquals(emptyList(), catalog.unmappedCategories())
        assertEquals(2, catalog.schemaVersion); assertEquals(162, catalog.entries.size); assertEquals(47, catalog.categories.size)
        val perSection = AdhkarSection.entries.associateWith { s -> catalog.entries.count { it.categoryId in s.categories } }
        assertEquals(listOf(25, 26, 11, 19, 3, 20, 10, 28, 20), AdhkarSection.entries.map { perSection[it] })
        val mapped = AdhkarSection.entries.flatMap { it.categories }
        assertEquals(mapped.size, mapped.toSet().size)
        assertEquals("morning", catalog.categories.single { it.id == "morning" }.resetBucket)
        assertEquals("evening", catalog.categories.single { it.id == "evening" }.resetBucket)
        assertTrue(catalog.entries.any { it.titleAr == "آية الكرسي" })
    }

    @Test fun releasedItemsPerSection() {
        assertEquals(listOf(25, 23, 11, 19, 3, 20, 10, 28, 20), AdhkarSection.entries.map { released(it).size })
        assertEquals(40, catalog.entries.count { it.quran().isNotEmpty() })
        assertTrue(catalog.entries.none { it.quran().isNotEmpty() && it.mayPublish(verifiedQuran = false) })
        assertEquals(21, released(AdhkarSection.MORNING, false).size); assertEquals(10, released(AdhkarSection.RUQYAH, false).size)
        assertEquals(14, released(AdhkarSection.SICKNESS, false).size)
    }

    @Test fun knownPassagesAndCounts() {
        assertEquals(listOf(QuranPassage(2, 255, 255)), item("MORNING_H75").quran())
        for (section in listOf("MORNING", "EVENING")) {
            assertEquals(listOf(112, 113, 114), catalog.entries.filter { it.id.startsWith("${section}_H76") }.map { it.quran().single().surah })
            assertTrue(catalog.entries.filter { it.id.startsWith("${section}_H76") }.all { it.repeatCount == 3 })
            assertEquals(7, item("${section}_H83").repeatCount)
        }
        assertEquals(100, item("MORNING_H91").repeatCount)
        assertEquals(listOf(112, 113, 114), item("SLEEP_H99").quran().map { it.surah })
        assertEquals(listOf(QuranPassage(2, 285, 286)), item("SLEEP_H101").quran())
        assertEquals(QuranPassage(43, 13, 14, 12), item("TRAVEL_H207").quran().first())
        assertTrue(catalog.entries.none { it.id == "MORNING_H97" || it.id == "AFTER_PRAYER_H69" || it.id == "SLEEP_H106" })
        val tasbih = (1..4).map { item("AFTER_PRAYER_H69_$it") }
        assertEquals(listOf(33, 33, 33, 1), tasbih.map { it.repeatCount })
        listOf("سُبْحَانَ", "الْحَمْدُ", "أَكْبَرُ", "قَدِيرٌ").forEachIndexed { i, word -> assertTrue(tasbih[i].texts().first().has(word), word) }
        assertEquals(listOf(33, 33, 34), (1..3).map { item("SLEEP_H106_$it").repeatCount })
    }

    @Test fun ruqyahAndSicknessInTheOwnersOrder() {
        val ruqyah = released(AdhkarSection.RUQYAH)
        assertEquals(listOf("1_1", "2_255", "2_285", "7_117", "10_79", "20_65", "37_1", "109_1", "112_1", "113_1", "114_1", "2_137", "2_155",
            "10_57", "17_82", "41_44", "59_21", "21_83").map { "RUQYAH_QURAN_$it" } + listOf("RUQYAH_VISIT_H148", "RUQYAH_PAIN_H243_1",
            "RUQYAH_PAIN_H243_2", "RUQYAH_PROPHET_R902", "RUQYAH_SUNNAH_H146", "RUQYAH_STOP_H216", "RUQYAH_FEAR_H113", "RUQYAH_SHAYATIN_H247",
            "RUQYAH_SLEEP_H107", "RUQYAH_JIBRIL_R908"), ruqyah.map { it.id })
        assertEquals(listOf("RUQYAH_VISIT_H148", "RUQYAH_PAIN_H243_2"), ruqyah.filter { it.repeatCount == 7 }.map { it.id })
        val sick = released(AdhkarSection.SICKNESS)
        assertEquals(listOf("SICK_QURAN_21_83", "SICK_QURAN_1_1", "SICK_QURAN_2_255", "SICK_QURAN_112_1", "SICK_QURAN_113_1", "SICK_QURAN_114_1",
            "PAIN_H243_1", "PAIN_H243_2", "SICK_WELLBEING_H82", "SICK_WELLBEING_H84", "SICK_DISTRESS_H122", "SICK_DISTRESS_H123",
            "SICK_DISTRESS_H124", "SICK_DISTRESS_H125", "SICK_WORRY_H120", "SICK_WORRY_H121", "SICK_HARDSHIP_H139", "SICK_TRUST_H128",
            "SICK_HAWQALA_H260_1", "CALAMITY_H154"), sick.map { it.id })
        assertEquals(listOf(1, 1, 1, 3, 3, 3, 3, 7, 3) + List(11) { 1 }, sick.map { it.repeatCount })
        assertEquals(listOf(QuranPassage(21, 83, 83, 5)), sick.first().quran())
        assertEquals(listOf(same("لاَ حَوْلَ وَلاَ قُوَّةَ إِلاَّ بِاللَّهِ")), item("SICK_HAWQALA_H260_1").texts().map(::same))
    }

    /** D254: «دعاء دخول السوق» and «أدعية الحج والعمرة»: only the words to say, with the counts the items give. */
    @Test fun marketAndHajjUmrah() {
        assertEquals("MARKET_H209", released(AdhkarSection.VARIOUS).last().id)
        assertEquals(listOf("variousDuas", "hajjUmrah", "ruqyah"), AdhkarSection.entries.map { it.id }.subList(5, 8))
        val hajj = released(AdhkarSection.HAJJ_UMRAH)
        // D255: in the order of the rites.
        assertEquals(listOf("HAJJ_TALBIYAH_H233", "HAJJ_TAWAF_START_NUSUK", "HAJJ_TAWAF_START_PRH", "HAJJ_TAWAF_PRH", "HAJJ_TAWAF_NUSUK",
            "HAJJ_CORNERS_H235", "HAJJ_ZAMZAM_PRH", "HAJJ_SAFA_MARWA_H236_1", "HAJJ_SAI_NUSUK", "HAJJ_ARAFAH_H237_1"), hajj.map { it.id })
        assertEquals(listOf(1, 1, 1, 1, 1, 1, 1, 3, 1, 1), hajj.map { it.repeatCount })
        val corners = item("HAJJ_CORNERS_H235")
        assertEquals(listOf(QuranPassage(2, 201, 201, 4)), corners.quran()); assertEquals(emptyList(), corners.texts())
        assertEquals(9, released(AdhkarSection.HAJJ_UMRAH, false).size)
        // D255: the pages' own words and spelling, most of them without vowel marks; never named as a required dua.
        assertEquals(listOf("اللهم إني أسألك علماً نافعاً ورزقاً واسعاً وشفاء من كل داء"), item("HAJJ_ZAMZAM_PRH").texts())
        assertTrue(hajj.filter { "_H2" !in it.id }.all { it.titleAr.startsWith("من ") })
        assertEquals("من بوابة القاصد", DhikrMessage.sourceLine(item("HAJJ_ZAMZAM_PRH"))); assertEquals("من منصة نسك", DhikrMessage.sourceLine(item("HAJJ_SAI_NUSUK")))
        for (e in hajj + item("MARKET_H209")) {
            assertEquals("مالك التطبيق (saud-ux) — قرار الاعتماد " + if (e.source.chapterNumber == 0) "D255" else "D254", e.review.reviewer)
            assertEquals("2026-12-25", e.review.reviewDate)
            for (text in e.texts()) for (mark in listOf("((", "))", "﴿")) assertFalse(mark in text, "${e.id}: the words alone")
        }
        assertTrue(item("MARKET_H209").texts().single().has("حَيٌّ لاَ يَمُوتُ"))
    }

    @Test fun everyEntryRecordsItsSource() {
        val riyad = mapOf("ruqyah_prophet" to 902, "ruqyah_jibril" to 908)
        for (e in catalog.entries) when {
            e.categoryId in riyad -> {
                assertEquals(riyad[e.categoryId], e.source.onlineItemId); assertTrue(e.source.onlineSource!!.startsWith("https://binbaz.org.sa/audios/"))
            }
            // D255: tawaf, Zamzam and sa'i, from «بوابة القاصد» (services.prh.gov.sa) and «نسك» (nusuk.sa).
            e.categoryId in setOf("hajj_tawaf_start", "hajj_tawaf", "hajj_zamzam", "hajj_sai") -> {
                val page = if (e.id.endsWith("_PRH")) "https://services.prh.gov.sa/ar/adiya.php?mode=" else "https://www.nusuk.sa/coming-for-umrah/umrah-duas/"
                assertEquals(page, e.source.onlineSource); assertEquals(page, e.rights.evidenceUrl); assertNull(e.source.onlineItemId)
                assertEquals(0, e.source.chapterNumber); assertFalse("حصن المسلم" in e.source.work, e.id)
            }
            e.categoryId == "ruqyah_quran" || e.categoryId == "sick_quran" -> {
                assertNull(e.source.onlineSource); assertEquals("https://qurancomplex.gov.sa/quran-dev/", e.rights.evidenceUrl)
                assertTrue(e.quran().isNotEmpty()); assertTrue(e.texts().all { it == "بسم الله الرحمن الرحيم" }, "${e.id}: no typed Quran text")
            }
            else -> {
                assertEquals("https://hisnmuslim.com/i/ar/${e.source.chapterNumber}", e.source.onlineSource); assertNotNull(e.source.onlineItemId)
            }
        }
    }

    @Test fun onlyTheWordsToReciteAreShown() {
        for (section in listOf(AdhkarSection.MORNING, AdhkarSection.EVENING, AdhkarSection.AFTER_PRAYER)) for (e in released(section)) for (text in e.texts()) {
            val words = DhikrPresentation.recitation(text, e.id, section)
            for (note in listOf("مرَّاتٍ", "مَرّاتٍ", "بَعْدَ صَلاةِ", "مِنْ صَلاَةِ", "وإذا أمسى قال", "وإذا أصبح", "((", "))")) {
                assertFalse(words.has(note), "${e.id}: $note")
            }
        }
        assertTrue(DhikrPresentation.isRepetitionNote("(ثلاثَ مرَّاتٍ).")); assertFalse(DhikrPresentation.isRepetitionNote("بسم الله الرحمن الرحيم"))
        assertTrue(said("MORNING_H78", AdhkarSection.MORNING).has("النُّشُورُ"))
        val evening = said("EVENING_H78", AdhkarSection.EVENING)
        assertTrue(evening.has("بك أمسينا") && evening.has("المصير") && !evening.has("النُّشُورُ"))
    }

    @Test fun eveningWordsAreForTheEvening() {
        val ids = released(AdhkarSection.EVENING).map { it.id }
        assertTrue("EVENING_H97" in ids); assertTrue(listOf("EVENING_H93", "EVENING_H94", "EVENING_H95").none { it in ids })
        val changed = mapOf(77 to "أَمْسَيْنَا وَأَمْسَى", 80 to "أَمْسَيْتُ أُشْهِدُكَ", 81 to "مَا أَمْسَى بِي", 90 to "أَمْسَيْنَا عَلَى")
        changed.forEach { (n, words) -> assertTrue(said("EVENING_H$n", AdhkarSection.EVENING).has(words), "H$n") }
        assertTrue(said("EVENING_H77", AdhkarSection.EVENING).let { it.has("هَذِهِ اللَّيْلَةِ") && !it.has("هَذَا الْيَوْمِ") && !it.has("بَعْدَهُ") })
        for (n in listOf(77, 78, 80, 81, 89, 90)) {
            val words = said("EVENING_H$n", AdhkarSection.EVENING)
            assertTrue(listOf("أَصْبَحْنَا", "أَصْبَحْتُ", "أَصْبَحَ بِي", "أَصْبَحْنا").none { words.has(it) }, "H$n: $words")
            assertFalse(DhikrPresentation.title(item("EVENING_H$n"), AdhkarSection.EVENING).startsWith("أصبح"))
        }
    }

    @Test fun afterPrayerRules() {
        val steps = (0..4).map { DhikrPresentation.istighfarStep(it) }
        assertEquals(listOf(0 to 3, 1 to 3, 2 to 3, 0 to 1, 1 to 1), steps.map { it.step to it.target })
        assertEquals("الاستغفار", steps[0].label); assertTrue("أَنْتَ السَّلَامُ" in steps[3].text)
        val items = released(AdhkarSection.AFTER_PRAYER)
        assertEquals(listOf(11, 9, 9, 10, 9), Prayer.entries.map { p -> items.count { DhikrPresentation.isSuitableAfter(it, p) } })
        assertEquals(listOf(3, 1, 1, 3, 1), Prayer.entries.map { DhikrPresentation.afterPrayerTarget(item("AFTER_PRAYER_H70"), it) })
        assertTrue("الفجر والمغرب" in DhikrPresentation.usageNote("AFTER_PRAYER_H72")!!.replace("صلاتَي ", ""))
        assertEquals(listOf(65, 100, 0), listOf(40 to 25, 70 to 50, 0 to 0).map { (m, e) -> DhikrPresentation.sharedDailyIstighfar(m, e) })
        assertTrue(DhikrPresentation.permitsOneWhenTired("EVENING_H92")); assertFalse(DhikrPresentation.permitsOneWhenTired("MORNING_H91"))
    }

    @Test fun lastEnteredPrayerIsNeverGuessed() {
        fun at(s: Long) = Instant.ofEpochSecond(s)
        val times = listOf(Prayer.ASR to at(16_000), Prayer.ISHA to at(22_000), Prayer.FAJR to at(6_000), Prayer.MAGHRIB to at(20_000), Prayer.DHUHR to at(12_000))
        val expected = mapOf(5_999L to null, 6_000L to Prayer.FAJR, 15_999L to Prayer.DHUHR, 20_000L to Prayer.MAGHRIB, 23_000L to Prayer.ISHA)
        expected.forEach { (now, prayer) -> assertEquals(prayer, DhikrPresentation.lastEnteredPrayer(at(now), times)?.first) }
        val night = listOf(Prayer.ISHA to at(20_000), Prayer.FAJR to at(30_000))
        assertEquals(Prayer.ISHA, DhikrPresentation.lastEnteredPrayer(at(29_999), night)?.first)
        assertNull(DhikrPresentation.lastEnteredPrayer(at(34_000), emptyList()))
    }

    @Test fun theGateRefusesAnythingIncomplete() {
        val text = catalog.entries.first { it.quran().isEmpty() }
        assertTrue(text.mayPublish(false))
        for (broken in listOf(text.copy(publishApproved = false), text.copy(review = text.review.copy(reviewer = "  ")),
            text.copy(review = text.review.copy(textStatus = "pending")), text.copy(rights = ContentRights("cleared_for_app_distribution")),
            text.copy(rights = ContentRights("cleared_for_app_distribution", "http://insecure.example")), text.copy(repeatCount = 0),
            text.copy(segments = emptyList()))) assertFalse(broken.mayPublish(true))
    }
}
