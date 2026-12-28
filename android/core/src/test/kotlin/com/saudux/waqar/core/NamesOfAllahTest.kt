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
    private fun name(text: String) = file.names.single { it.name == text }

    @Test fun ninetyNineNamesEachWithItsOwnPhoto() {
        assertEquals(99, file.names.size)
        assertEquals(99, file.names.map { it.name }.toSet().size)
        assertEquals(81, file.names.count { it.verses.isNotEmpty() })
        assertEquals(99, file.names.map { it.photo }.toSet().size)
        file.names.forEach { assertTrue(File(folder, it.photo + ".webp").isFile, it.name) }
    }

    @Test fun everyVerseIsInTheMushafAndHasItsTafsir() = file.names.flatMap { it.verses }.forEach {
        assertNotNull(Bundled.quran.verse(it.key))
        assertTrue(it.tafsir.isNotBlank())
    }

    /** A short meaning is quoted, so its words must be in the tafsir it names. */
    @Test fun meaningsAreQuotedFromTheirTafsir() = file.names.filter { it.meaning != null }.forEach { n ->
        val verse = n.verses.single { it.surah == n.meaningSurah && it.ayah == n.meaningAyah }
        assertTrue(n.meaning!!.removeSuffix(".") in verse.tafsir, n.name)
    }

    /** Turn this around only with the scholar's written answer (D266). */
    @Test fun waitsForTheScholar() = assertFalse(file.reviewed)

    @Test fun oneNameADayAroundAndAround() {
        assertEquals("اللطيف", file.ofDay(monday).name)
        assertEquals("المؤمن", file.ofDay(monday.plusDays(1)).name)
        assertEquals("اللطيف", file.ofDay(monday.plusDays(99)).name)
        assertEquals("اللطيف", file.ofDay(monday.minusDays(99)).name)
        assertEquals(99, (0L until 99).map { file.ofDay(monday.plusDays(it)).id }.toSet().size)
        assertEquals("المؤمن", file.fromToday(monday)[1].name)
        assertEquals(99, file.fromToday(monday).toSet().size)
    }

    @Test fun saysWhenANameComes() {
        assertEquals("اسم اليوم · الاثنين 19 رجب", file.dayText(name("اللطيف"), monday))
        assertEquals("سيكون اسم اليوم غدًا، الثلاثاء 20 رجب", file.dayText(name("المؤمن"), monday))
        assertEquals("سيكون اسم اليوم الأربعاء 21 رجب، بعد يومين", file.dayText(name("المتعالي"), monday))
        assertEquals("سيكون اسم اليوم السبت 8 شعبان، بعد 19 يومًا", file.dayText(name("الودود"), monday))
    }

    @Test fun searchForgivesLetterForms() {
        assertEquals(listOf("الودود"), file.search("الود").map { it.name })
        assertEquals(listOf("المؤمن"), file.search("المومن").map { it.name })
        assertTrue(name("الأعلى") in file.search("الاعلي"))
        assertEquals(99, file.search(" ").size)
        assertTrue(file.search("زززز").isEmpty())
    }

    @Test fun aNameWithNoVerseHasOnlyItself() {
        assertEquals(listOf(NameCardText.NONE), NameCardText.choices(name("الباسط")))
        assertEquals(4, NameCardText.choices(name("الودود")).size)
        assertEquals(NameCardText.AYAH, NameCardText.of(""))
    }

    @Test fun theReminderHasAnIdTheAlarmsCanRead() =
        assertEquals(NameReminder.ID, PanelCustomReminders.reminderId("x" + PanelCustomReminders.NOTICE_PART + NameReminder.ID))
}
