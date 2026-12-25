package com.saudux.waqar.core

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlinx.serialization.json.Json

/** D243: the owner's pages. */
class PanelPagesTest {
    private fun json(text: String) = Json.parseToJsonElement(text)

    @Test fun pagesAndTheirBlocks() {
        val pages = PanelPages.parse(json(
            """[{"id":"eid","title":" العيد ","blocks":[
                 {"h":"تهنئة"},{"p":"تقبل الله منا ومنكم"},{"image":"pages/eid.jpg"},{"button":"افتح المصحف","opens":"quran"},
                 {"verse":"2:255"},{"dhikr":"MORNING_H83"},
                 {"h":""},{"p":"${"ا".repeat(1201)}"},{"image":"../x.jpg"},{"button":"لا شيء","opens":"mars"},{"button":"بلا وجهة"},
                 {"verse":"115:1"},{"verse":"2:0"},{"verse":"2-255"},{"dhikr":"a b"},{"mars":"x"},7]},
               {"id":"eid","title":"مكرر"},{"id":"off","title":"x","hidden":true},{"id":"Bad","title":"x"},{"id":"notitle"},
               {"id":"empty","title":"صفحة"}]""",
        ))
        assertEquals(listOf("eid", "empty"), pages.map { it.id })
        assertEquals(
            PanelPage("eid", "العيد", listOf(
                PageBlock.Heading("تهنئة"), PageBlock.Paragraph("تقبل الله منا ومنكم"), PageBlock.Image("pages/eid.jpg"),
                PageBlock.Button("افتح المصحف", PanelOpens.Place(PanelPlace.QURAN)), PageBlock.Verse(VerseKey(2, 255)), PageBlock.Dhikr("MORNING_H83"),
            )),
            pages[0],
        )
        assertEquals(PanelPage("empty", "صفحة", emptyList()), pages[1])
    }

    @Test fun limitsAndLookups() {
        val blocks = List(40) { "{\"h\":\"x\"}" }.joinToString(",")
        val many = (1..25).joinToString(",", "[", "]") { "{\"id\":\"p$it\",\"title\":\"t\",\"blocks\":[$blocks]}" }
        val pages = PanelPages.parse(json(many))
        assertEquals(PanelPages.MAX_PAGES, pages.size)
        assertEquals(PanelPages.MAX_BLOCKS, pages[0].blocks.size)
        val raw = mapOf(PanelPages.KEY to json("""[{"id":"a","title":"t"},{"id":"b","title":"t","hidden":true}]"""))
        assertEquals("a", PanelPages.find(raw, "a")?.id)
        assertNull(PanelPages.find(raw, "b"), "a hidden page does not open")
        assertEquals(emptyList(), PanelPages.parse(json("{}")))
    }
}
