package com.saudux.waqar.core

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertSame
import kotlinx.serialization.json.Json

/** D243: `home_sections` extended to the whole Home; a D240 list keeps Home as it is. */
class PanelHomeTest {
    private fun layout(text: String) = PanelHome.parse(Json.parseToJsonElement(text))
    private fun ids(layout: HomeLayout?) = layout!!.parts.map {
        when (it) {
            is HomePart.Own -> it.id
            HomePart.Announcement -> "announcement"
            is HomePart.Card -> it.card.id
        }
    }

    @Test fun aD240ListOrNothingKeepsHomeAsItIs() {
        assertNull(PanelHome.parse(null))
        assertNull(layout("{}"))
        assertNull(layout("[]"))
        assertNull(layout("""[{"id":"verse"},{"id":"reading","hidden":true},{"id":"card-eid","title":"عيد"}]"""), "only the last four and a card")
    }

    @Test fun theListLaysOutTheWholeHome() {
        assertEquals(
            listOf("shortcuts", "verse", "prayer_times", "ramadan", "title", "announcement", "friday", "reading", "progress"),
            ids(layout("""[{"id":"shortcuts"},{"id":"verse"}]""")),
        )
        assertEquals(
            listOf("prayer_times", "ramadan", "shortcuts", "title", "announcement", "friday", "reading", "progress", "verse"),
            ids(layout("""[{"id":"prayer_times"}]""")),
            "the app's own order",
        )
    }

    @Test fun hiddenPartsAreLeftOutAndTheAnnouncementKeepsItsPlace() {
        assertEquals(
            listOf("prayer_times", "announcement", "verse", "shortcuts", "friday", "reading"),
            ids(layout("""[{"id":"prayer_times"},{"id":"ramadan","hidden":true},{"id":"title","hidden":true},{"id":"verse"},
                {"id":"progress","hidden":true},{"id":"title"},{"id":"mars"},7,{"id":"progress","hidden":"yes"}]""")),
        )
    }

    @Test fun ownerCards() {
        val parsed = layout(
            """[{"id":"title"},{"id":"card-eid","title":" عيدكم مبارك ","body":"تقبل الله","image":"home/eid.webp","opens":"page:eid"},
               {"id":"card-bad"},{"id":"card-long","title":"${"ا".repeat(61)}"},{"id":"card-off","title":"x","hidden":true},
               {"id":"card-pic","body":"b","image":"../x.jpg","opens":"mars"},{"id":"Card-X","title":"x"}]""",
        )
        assertEquals(listOf("title", "announcement", "card-eid", "card-pic", "prayer_times", "ramadan", "shortcuts", "friday", "reading", "progress", "verse"), ids(parsed))
        assertEquals(
            HomeOwnerCard("card-eid", "عيدكم مبارك", "تقبل الله", "home/eid.webp", PanelOpens.Page("eid")),
            (parsed!!.parts[2] as HomePart.Card).card,
        )
        assertEquals(HomeOwnerCard("card-pic", "", "b", null, PanelOpens.None), (parsed.parts[3] as HomePart.Card).card)
    }

    @Test fun shortcutItems() {
        assertEquals(PanelHome.SHORTCUTS, layout("""[{"id":"shortcuts"}]""")!!.shortcuts)
        assertEquals(listOf("qibla", "quran"), layout("""[{"id":"shortcuts","items":["qibla","mars","quran","qibla"]}]""")!!.shortcuts)
        assertEquals(PanelHome.SHORTCUTS, layout("""[{"id":"shortcuts","items":[]}]""")!!.shortcuts, "at least one")
        assertEquals(PanelHome.SHORTCUTS, layout("""[{"id":"shortcuts","items":"quran"}]""")!!.shortcuts)
    }

    @Test fun theSameValueIsReadOnce() {
        val raw = mapOf(PanelHome.KEY to Json.parseToJsonElement("""[{"id":"title"}]"""))
        assertSame(PanelHome.of(raw), PanelHome.of(raw))
    }
}
