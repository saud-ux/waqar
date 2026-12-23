package com.saudux.waqar.core

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlinx.serialization.json.Json

/** D243: `more_rows`, and «المزيد» drawn from it. */
class PanelMoreTest {
    private fun rows(text: String) = PanelMore.parse(Json.parseToJsonElement(text))

    @Test fun withoutTheKeyThePageIsAsItWas() {
        assertNull(PanelMore.parse(null))
        assertNull(rows("{}"))
        assertEquals(PanelMore.DEFAULT, PanelMore.of(emptyMap()))
        assertEquals(PanelMore.DEFAULT, rows("[]"))
        val page = PanelMore.blocks(PanelMore.DEFAULT.filter { it.id != "lock_widget_text" })
        fun row(vararg ids: String) = MoreBlock.Rows(ids.map { MoreRow(it) })
        fun card(id: String) = MoreBlock.Card(MoreRow(id))
        assertEquals(
            listOf(
                card("calendar"),
                MoreBlock.Title("الصلاة"), row("prayer_times", "location", "notifications", "adhan_sound"),
                MoreBlock.Title("المواسم والأماكن"), row("ramadan", "umrah"),
                MoreBlock.Title("التطبيق"), row("share_cards", "wallet_cards"), card("language"), card("appearance"), card("feedback"),
                row("licenses"),
            ),
            page,
        )
    }

    @Test fun theListedComeFirstAndTheRestKeepTheirOrder() {
        val parsed = rows(
            """[{"id":"feedback","title":"رأيك"},{"id":"umrah","hidden":true},{"id":"location","hidden":true},{"id":"licenses","hidden":true},
               {"id":"prayer_times","title":"${"ا".repeat(61)}","subtitle":" كل يوم "},{"id":"feedback","hidden":true},{"id":"mars"},5]""",
        )!!
        assertEquals(MoreRow("feedback", "رأيك"), parsed[0])
        assertEquals(MoreRow("location"), parsed[1], "location cannot be hidden")
        assertEquals(MoreRow("licenses"), parsed[2])
        assertEquals(MoreRow("prayer_times", null, "كل يوم"), parsed[3], "a title too long keeps the app's own")
        assertEquals(
            listOf("feedback", "location", "licenses", "prayer_times", "calendar", "notifications", "adhan_sound", "ramadan",
                "share_cards", "wallet_cards", "language", "appearance", "lock_widget_text"),
            parsed.map { it.id },
        )
    }

    @Test fun linkRows() {
        val parsed = rows(
            """[{"id":"link-eid","title":"صفحة العيد","subtitle":"تهنئة","opens":"page:eid"},{"id":"link-none"},
               {"id":"link-off","title":"x","hidden":true},{"id":"link-web","title":"الموقع","opens":"mars"},{"id":"Link-X","title":"x"}]""",
        )!!
        assertEquals(MoreRow("link-eid", "صفحة العيد", "تهنئة", PanelOpens.Page("eid")), parsed[0])
        assertEquals(MoreRow("link-web", "الموقع", null, PanelOpens.None), parsed[1])
        assertEquals(PanelMore.OWN, parsed.drop(2).map { it.id })
    }

    @Test fun groupTitlesFollowTheRows() {
        val page = PanelMore.blocks(listOf(MoreRow("umrah"), MoreRow("link-a", "a", opens = PanelOpens.None), MoreRow("prayer_times"), MoreRow("calendar"), MoreRow("adhan_sound")))
        assertEquals(
            listOf(
                MoreBlock.Title("المواسم والأماكن"), MoreBlock.Rows(listOf(MoreRow("umrah"), MoreRow("link-a", "a", opens = PanelOpens.None))),
                MoreBlock.Title("الصلاة"), MoreBlock.Rows(listOf(MoreRow("prayer_times"))), MoreBlock.Card(MoreRow("calendar")),
                MoreBlock.Rows(listOf(MoreRow("adhan_sound"))),
            ),
            page,
        )
    }
}
