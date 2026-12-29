package com.saudux.waqar.core

import java.io.File
import java.time.LocalDate
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNotNull
import kotlin.test.assertTrue

class NamesOfAllahTest {
    private val folder = File(System.getProperty("waqar.ios"), "phase-08/WaqarXcodeStarter/App/Resources/Names")
    private val file = NamesOfAllah.parse(File(folder, "waqar_names.json").readText())
    private val monday = LocalDate.of(2026, 12, 28)

    /** The list itself is the owner's to decide (D281), so no count and no single name is written here. */
    private val all = file.names.size
    private val withVerses = file.names.first { it.verses.isNotEmpty() }

    @Test fun eachNameIsWholeAndHasItsOwnPhoto() {
        assertTrue(all > 90)
        assertEquals(all, file.names.map { it.name }.toSet().size)
        assertEquals(all, file.names.map { it.photo }.toSet().size)
        file.names.forEach { assertTrue(it.hadith == null || it.hadithSource != null, it.name) }
        file.names.filter { it.explanation != null }.forEach { assertTrue(it.url!!.startsWith("https://"), it.name) }
        assertEquals("التفسير الميسر · مجمع الملك فهد لطباعة المصحف الشريف", file.tafsirCredit)
        file.names.forEach { assertTrue(File(folder, it.photo + ".webp").isFile, it.name) }
    }

    @Test fun everyVerseIsInTheMushafAndHasItsTafsir() = file.names.flatMap { it.verses }.forEach {
        assertNotNull(Bundled.quran.verse(it.key))
        assertTrue(it.tafsir.isNotBlank())
    }

    /** A short meaning is quoted, so its words must be in the tafsir it names. */
    @Test fun meaningsAreQuotedFromTheirTafsir() = file.names.filter { it.shortMeaning != null }.forEach { n ->
        val verse = n.verses.single { it.surah == n.meaningSurah && it.ayah == n.meaningAyah }
        assertTrue(n.meaning!!.removeSuffix(".") in verse.tafsir, n.name)
    }

    /** By the owner's decision (D281): the library itself is the review. */
    @Test fun isReviewed() = assertTrue(file.reviewed)

    @Test fun oneNameADayAroundAndAround() {
        val today = file.ofDay(monday)
        assertEquals(file.firstName, today.id)
        assertEquals(today, file.ofDay(monday.plusDays(all.toLong()))); assertEquals(today, file.ofDay(monday.minusDays(all.toLong())))
        assertEquals(all, (0L until all).map { file.ofDay(monday.plusDays(it)).id }.toSet().size)
        assertEquals(file.ofDay(monday.plusDays(1)), file.fromToday(monday)[1])
        assertEquals(all, file.fromToday(monday).toSet().size)
    }

    @Test fun saysWhenANameComes() {
        val coming = file.fromToday(monday)
        assertEquals("اسم اليوم · الاثنين 19 رجب", file.dayText(coming[0], monday))
        assertEquals("سيكون اسم اليوم غدًا، الثلاثاء 20 رجب", file.dayText(coming[1], monday))
        assertEquals("سيكون اسم اليوم الأربعاء 21 رجب، بعد يومين", file.dayText(coming[2], monday))
        assertEquals("سيكون اسم اليوم الخميس 6 شعبان، بعد 17 يومًا", file.dayText(coming[17], monday))
    }

    @Test fun searchForgivesLetterForms() {
        for (name in file.names) assertTrue(name in file.search(name.name.replace('أ', 'ا').replace('ؤ', 'و').replace('ى', 'ي')), name.name)
        assertEquals(all, file.search(" ").size)
        assertTrue(file.search("زززز").isEmpty())
    }

    @Test fun aCardOffersWhatTheNameHas() {
        fun name(verses: Int, hadith: String?, meaning: String?) = NameOfAllah(1, "أ", verses = List(verses) { NameVerse(1, 1, "ت") }, hadith = hadith, hadithSource = hadith?.let { "رواه" }, meaning = meaning, source = meaning?.let { "س" })
        assertEquals(listOf("ayah", "tafsir", "both", "none"), NameCardText.choices(name(1, null, null)).map { it.id })
        assertEquals(listOf("ayah", "tafsir", "both", "meaning", "none"), NameCardText.choices(name(1, null, "م")).map { it.id })
        assertEquals(listOf("tafsir", "meaning", "none"), NameCardText.choices(name(0, "ح", "م")).map { it.id })
        // Too long for a card, and never shortened.
        assertEquals(listOf("meaning", "none"), NameCardText.choices(name(0, "ح".repeat(1000), "م")).map { it.id })
        assertEquals(listOf("none"), NameCardText.choices(name(0, null, null)).map { it.id })
        assertEquals(NameCardText.AYAH, NameCardText.of(""))
    }

    @Test fun thePanelsRowIsReadFieldByField() {
        fun row(text: String) = PanelNames.parse(kotlinx.serialization.json.Json.parseToJsonElement(text))
        assertEquals(PanelNames(), PanelNames.parse(null))
        assertEquals(PanelNames(), row("[1]"))
        val full = row("""{"file":"names/a1.json","visible":true,"home":false,"reminder":{"title":"اسم","body":"نص","time":"21:30"}}""")
        assertEquals(PanelNames("names/a1.json", true, false, "اسم", "نص", java.time.LocalTime.of(21, 30)), full)
        assertEquals(PanelNames(visible = null), row("""{"file":"../x","visible":"yes","reminder":{"time":"25:00"}}"""))
        assertEquals("اسم", NameReminder.of(full).title)
        assertEquals(java.time.LocalTime.of(8, 0), NameReminder.time(PanelNames()))
        assertEquals(java.time.LocalTime.of(6, 15), NameReminder.time(full, "375"))
        assertEquals(NameReminder.time(full), NameReminder.time(full, "1440"))
    }

    @Test fun theOwnerChoosesThePartsTheFontAndTheCard() {
        fun row(text: String) = PanelNames.parse(kotlinx.serialization.json.Json.parseToJsonElement(text))
        val p = row("""{"show":{"strip":false,"date":true,"x":false},"font":"amiri","name_size":1.2,"text_size":9,"card":{"texts":["none","ayah","y"],"first":"none"}}""")
        assertFalse(p.shows(PanelNames.Part.STRIP))
        assertEquals(PanelNames.Part.entries.size - 1, PanelNames.Part.entries.count(p::shows))
        assertEquals(listOf(1.2f, 1f), listOf(p.nameSize, p.textSize))
        assertEquals(listOf(NameCardText.AYAH, NameCardText.NONE), p.cardTexts(withVerses))
        assertEquals(NameCardText.NONE, p.firstCardText)
        assertEquals(NameCardText.choices(withVerses), PanelNames().cardTexts(withVerses))
        assertEquals(NameCardText.choices(withVerses), row("""{"card":{"texts":["x"]}}""").cardTexts(withVerses))
    }

    @Test fun wordsOfTheNamesJoinThePanelsOwn() {
        val config = AppConfig.parse("""[{"key":"names_of_allah","value":{"words":{"الشرح":"المعنى","في القرآن":"مواضعه","ورد في {}":"بلا خانة"}}},{"key":"strings","value":{"ar":{"الشرح":"التفسير"}}}]""")!!
        assertEquals(mapOf("الشرح" to "التفسير", "في القرآن" to "مواضعه"), config.strings["ar"])
    }

    @Test fun aListFromThePanelIsCheckedBeforeItIsUsed() {
        fun list(names: String, first: Int = 1) = """{"reviewed":true,"tafsirName":"ت","firstDay":"2026-12-28","firstName":$first,"names":[$names]}"""
        val good = NamesOfAllah.parse(list("""{"id":1,"name":"أ","hidden":true},{"id":2,"name":"ب","image":"names/p.jpg","hadith":"نص","veil":7},{"id":3,"name":"ج","image":"../x","tint":"bad","verses":[{"surah":115,"ayah":1,"tafsir":""}]}"""))
        assertEquals(listOf(2, 3), good.names.map { it.id })
        assertEquals(2, good.firstName)
        assertEquals("names/p.jpg", good.names[0].image)
        assertEquals(0.9f, good.names[0].veil)
        assertEquals(listOf(NameCardText.TAFSIR, NameCardText.NONE), NameCardText.choices(good.names[0]))
        assertEquals(null, good.names[1].image)
        assertTrue(good.names[1].verses.isEmpty())
        assertEquals(0x0D1A15L, good.names[1].tintRgb)
        for (bad in listOf("", "{}", list(""), list("""{"id":1,"name":"أ"},{"id":1,"name":"ب"}"""))) assertTrue(runCatching { NamesOfAllah.parse(bad) }.isFailure, bad)
    }

    @Test fun theReminderHasAnIdTheAlarmsCanRead() =
        assertEquals(NameReminder.ID, PanelCustomReminders.reminderId("x" + PanelCustomReminders.NOTICE_PART + NameReminder.ID))
}
