package com.saudux.waqar.core

import java.io.File
import java.time.LocalDate

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** D289. The same days as the iPhone's `DailyHadithTests`. */
class DailyHadithTest {
    private val list = DailyHadith.parse(File(System.getProperty("waqar.ios"), "phase-08/WaqarXcodeStarter/App/Resources/${DailyHadith.ASSET}").readText())
    private fun id(day: String) = list.ofDay(LocalDate.parse(day)).id

    @Test fun days() {
        assertEquals(list.general.last(), id("2026-12-31"))
        assertEquals(list.friday[0], id("2027-01-01"))
        assertEquals(list.friday[1], id("2027-01-08"))
        assertEquals(list.general[1], id("2027-01-02"))
        assertEquals(list.days["9-1"], id("2027-02-08"))
        assertEquals(list.days["12-9"], id("2027-05-15"))
    }

    @Test fun everyTextIsWhole() {
        assertEquals(341, list.hadiths.size)
        for (item in list.hadiths) {
            assertEquals("صحيح", item.grade)
            assertFalse(item.quote.isBlank() || item.explanation.isBlank() || item.attribution.isBlank(), "${item.id}")
            assertTrue(item.topics.all { it in list.topics.indices })
        }
        assertFalse(list.reviewed)
    }

    @Test fun search() {
        assertTrue(list.search("يحب لأخيه", null).any { it.id == 4717 })
        assertEquals(341, list.search("", null).size)
        assertTrue(list.search("", 2).all { 2 in it.topics })
        assertTrue(list.search("ككككك", null).isEmpty())
    }

    @Test fun panel() {
        fun row(text: String) = PanelHadith.parse(kotlinx.serialization.json.Json.parseToJsonElement(text))
        assertEquals(PanelHadith(), PanelHadith.parse(null))
        assertEquals(PanelHadith(), row("[1]"))
        assertEquals(PanelHadith(visible = true, onHome = false), row("""{"visible":true,"home":false}"""))
    }
}
