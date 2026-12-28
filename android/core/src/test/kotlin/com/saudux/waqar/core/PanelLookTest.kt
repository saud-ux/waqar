package com.saudux.waqar.core

import java.time.LocalDate
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertIs
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject

/** D267 `look`, `defaults`, `numbers`, `lists`, and what was added to the older keys. */
class PanelLookTest {
    private fun json(text: String) = Json.parseToJsonElement(text)
    private fun panel(text: String) { val rows = json(text) as JsonObject; PanelReader.read = { rows[it] } }

    @AfterTest fun reset() { PanelReader.read = { null } }

    @Test fun aWrongLookIsTheAppsOwn() {
        for (bad in listOf("null", "[]", "3", """{"colors":[],"corners":"2","text":{"home":"1.2"},"hide":{},"size":3}""",
            """{"colors":{"light":{"card":"red"}},"corners":9,"text":{"reader":1.2,"home":3},"hide":["mushaf"]}""")) assertEquals(PanelLook.NONE, PanelLook.parse(json(bad)), bad)
    }

    @Test fun coloursByNameAndByTheAppsOwnHex() {
        val look = PanelLook.parse(json("""{"colors":{"light":{"card":"#ffffff","#2B5A3C":"#203A5C"},"all":{"#D6A954":"#101010"}}}"""))
        assertEquals(0xFFFFFFL, look.color(0xFFFAF3, PanelLook.LIGHT))
        assertEquals(0x203A5CL, look.color(0x2B5A3C, PanelLook.LIGHT))
        assertEquals(0x2B5A3CL, look.color(0x2B5A3C, PanelLook.DARK))
        assertEquals(0x101010L, look.color(0xD6A954, PanelLook.OLIVE))
        assertEquals(0x101010L, look.color(0xD6A954, null))
    }

    @Test fun wordsThatWouldBeHardToReadChangeNothing() {
        assertTrue(PanelLook.parse(json("""{"colors":{"light":{"ink":"#C0B8A8"}}}""")).colors.isEmpty())
        assertTrue(PanelLook.parse(json("""{"colors":{"dark":{"card":"#E0E0E0"}}}""")).colors.isEmpty())
        assertTrue(PanelLook.parse(json("""{"colors":{"olive":{"accent":"#1C2620"}}}""")).colors.isEmpty())
        // The dark look alone is refused; the light one is good and stays.
        assertEquals(setOf(PanelLook.LIGHT), PanelLook.parse(json("""{"colors":{"light":{"card":"#FFFFFF"},"dark":{"page":"#FFFFFF"}}}""")).colors.keys)
        // Changing each look's own ink under «all» is checked in all three.
        assertTrue(PanelLook.parse(json("""{"colors":{"all":{"#121110":"#F0F0F0"}}}""")).colors.isEmpty())
    }

    @Test fun sizesStayWithinWhatStillFits() {
        val look = PanelLook.parse(json("""{"text":{"all":1.3,"home":1.3,"more":0.9},"size":{"home":0.9},"corners":0,"new":["badr"]}"""))
        assertEquals(1.4f, look.text("home"))
        assertEquals(1.3f, look.text("quran"))
        assertEquals(1.17f, look.text("more"), 0.001f)
        assertEquals(0.9f, look.size("home"))
        assertEquals(1f, look.size("more"))
        assertEquals(0f, look.corners)
        assertTrue(look.isNew("badr", own = false))
        assertFalse(look.isNew("widgets", own = true))
        assertTrue(PanelLook.NONE.isNew("widgets", own = true))
    }

    @Test fun firstChoices() {
        panel("""{"defaults":{"appearance":"pink","adhan_sound":"second","adhkar_text":2,"reader_text":1,"share_text":1.3,"lock_notice":false,"notices":["adhan","x"]}}""")
        assertNull(PanelDefaults.of(PanelDefaults.Choice.APPEARANCE))
        assertEquals("second", PanelDefaults.of(PanelDefaults.Choice.ADHAN_SOUND))
        assertEquals("2", PanelDefaults.of(PanelDefaults.Choice.ADHKAR_TEXT))
        assertEquals("1.0", PanelDefaults.of(PanelDefaults.Choice.READER_TEXT))
        assertEquals("1.3", PanelDefaults.of(PanelDefaults.Choice.SHARE_TEXT))
        assertEquals("false", PanelDefaults.of(PanelDefaults.Choice.LOCK_NOTICE))
        assertEquals(setOf(NoticeKind.ADHAN), PanelDefaults.firstNotices())
        panel("{}")
        assertNull(PanelDefaults.firstNotices())
    }

    @Test fun numbersOutOfRangeAreTheAppsOwn() {
        panel("""{"numbers":{"iftar_minutes":15,"controls_seconds":0,"entered_minutes":"10"}}""")
        assertEquals(15.0, PanelNumbers.of(PanelNumbers.Number.IFTAR_MINUTES))
        assertEquals(2.5, PanelNumbers.of(PanelNumbers.Number.CONTROLS_SECONDS))
        assertEquals(30.0, PanelNumbers.of(PanelNumbers.Number.ENTERED_MINUTES))
    }

    @Test fun listsAreIdsOnlyAndNeverEmpty() {
        panel("""{"lists":{"iftar_dua":["IFTAR_H177"],"tasbih":[],"calendar_dhikr":["نص مكتوب"],"widgets":{"order":["c","a"],"hide":["b","z"]},"share_fonts":{"hide":["a","b","c"]}}}""")
        assertEquals(listOf("IFTAR_H177"), PanelLists.of(PanelLists.Adhkar.IFTAR, listOf("IFTAR_H176")))
        assertEquals(listOf("own"), PanelLists.of(PanelLists.Adhkar.TASBIH, listOf("own")))
        assertEquals(listOf("own"), PanelLists.of(PanelLists.Adhkar.CALENDAR, listOf("own")))
        assertEquals(listOf("c", "a", "d"), PanelLists.arranged(PanelLists.Order.WIDGETS, listOf("a", "b", "c", "d")) { it })
        assertEquals(listOf("a", "b", "c"), PanelLists.arranged(PanelLists.Order.SHARE_FONTS, listOf("a", "b", "c")) { it })
    }

    @Test fun newPlacesTheAppsOwnLinksAndTheAnnouncementsDays() {
        assertEquals(PanelOpens.Place(PanelPlace.WIDGETS), PanelOpens.parse("widgets"))
        assertEquals(DeepLink.QuranPage(293), assertIs<PanelOpens.App>(PanelOpens.parse("waqar://quran/page/293")).link)
        val shown = AppConfig.announcement(json("""{"id":"a","active":true,"title":"ت","image":"../x","from":"2027-01-01","until":"2027-01-03"}"""))!!
        assertNull(shown.image)
        assertEquals(listOf(false, true, true, false), listOf("2026-12-31", "2027-01-01", "2027-01-03", "2027-01-04").map { shown.isOn(LocalDate.parse(it)) })
        assertTrue(AppConfig.announcement(json("""{"id":"a","active":true,"title":"ت"}"""))!!.isOn(LocalDate.parse("2030-01-01")))
        val once = PanelCustomReminders.parse(json("""[{"id":"c-1","title":"ت","body":"ن","time":"09:00","date":"2027-02-01"},{"id":"c-2","title":"ت","body":"ن","time":"09:00","date":"soon"}]"""))
        assertEquals(listOf("c-1"), once.map { it.id })
        assertEquals(listOf(true, false), listOf("2027-02-01", "2027-02-02").map { once[0].isOn(LocalDate.parse(it)) })
    }
}
