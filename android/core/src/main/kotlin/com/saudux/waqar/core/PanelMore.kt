package com.saudux.waqar.core

import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * D243: one row or card of «المزيد». A null [title] or [subtitle] keeps the app's own words. A new link row
 * (`link-…`) has its own [title] and [opens]; the app's own rows have no [opens].
 */
data class MoreRow(val id: String, val title: String? = null, val subtitle: String? = null, val opens: PanelOpens? = null) {
    val isLink: Boolean get() = opens != null
}

/** D243: «المزيد» as it is drawn: group titles, rows together in one rounded group, and the cards on their own. */
sealed interface MoreBlock {
    /** A group title, as the app's own Arabic word (the screen passes it to tr()). */
    data class Title(val arabic: String) : MoreBlock
    data class Rows(val rows: List<MoreRow>) : MoreBlock
    data class Card(val row: MoreRow) : MoreBlock
}

/** D243, `more_rows` (docs/backend/app-config/D243-apps.md). */
object PanelMore {
    const val KEY = "more_rows"
    /** The app's own rows and cards, in its own order. */
    val OWN = listOf(
        "calendar", "prayer_times", "location", "notifications", "adhan_sound", "ramadan", "umrah",
        "share_cards", "wallet_cards", "language", "appearance", "lock_widget_text", "feedback", "licenses",
    )
    /** These cannot be hidden. */
    val FIXED = setOf("location", "notifications", "licenses")
    /** Drawn as cards of their own, not as rows. */
    val CARDS = setOf("calendar", "language", "appearance", "lock_widget_text", "feedback")
    /** The app's group titles; a row of another group (or a link row) does not start one. */
    private val GROUPS = mapOf(
        "prayer_times" to "الصلاة", "location" to "الصلاة", "notifications" to "الصلاة", "adhan_sound" to "الصلاة",
        "ramadan" to "المواسم والأماكن", "umrah" to "المواسم والأماكن",
        "share_cards" to "التطبيق", "wallet_cards" to "التطبيق", "language" to "التطبيق", "appearance" to "التطبيق",
        "lock_widget_text" to "التطبيق", "feedback" to "التطبيق",
    )
    val DEFAULT = OWN.map { MoreRow(it) }
    private val linkId = Regex("link-[a-z0-9-]{1,40}")

    private val memo = PanelKeyMemo { parse(it) ?: DEFAULT }

    /** The rows of the config now, before the switches and the app's own conditions; the app's own when the key is missing or bad. */
    fun of(raw: Map<String, JsonElement>): List<MoreRow> = memo.of(raw[KEY])

    /** The listed first, in order, then the others in the app's order; minus the hidden. Null when it is not a list. */
    fun parse(value: JsonElement?): List<MoreRow>? {
        val list = value as? JsonArray ?: return null
        // A null row is hidden.
        val listed = LinkedHashMap<String, MoreRow?>()
        for (item in list) {
            val fields = item as? JsonObject ?: continue
            val id = PanelRead.text(fields, "id") ?: continue
            if (id in listed) continue
            val hidden = PanelRead.flag(fields, "hidden") == true
            val title = PanelRead.words(fields, "title", 60)
            val subtitle = PanelRead.words(fields, "subtitle", 80)
            when {
                id in OWN -> listed[id] = if (hidden && id !in FIXED) null else MoreRow(id, title, subtitle)
                linkId.matches(id) -> {
                    if (hidden) { listed[id] = null; continue }
                    // A link row needs its own title.
                    title ?: continue
                    listed[id] = MoreRow(id, title, subtitle, PanelOpens.of(fields["opens"]))
                }
            }
        }
        return listed.values.filterNotNull() + OWN.filter { it !in listed }.map { MoreRow(it) }
    }

    /**
     * The page from [rows] that are shown: a group title before the first row of each group, rows next to each other
     * in one rounded group, a card on its own. With [DEFAULT] this is the page as it was before D243.
     */
    fun blocks(rows: List<MoreRow>): List<MoreBlock> {
        val blocks = mutableListOf<MoreBlock>()
        val run = mutableListOf<MoreRow>()
        fun flush() {
            if (run.isNotEmpty()) blocks += MoreBlock.Rows(run.toList())
            run.clear()
        }
        var group: String? = null
        for (row in rows) {
            val title = GROUPS[row.id]
            if (title != null && title != group) {
                flush()
                blocks += MoreBlock.Title(title)
                group = title
            }
            if (row.id in CARDS) { flush(); blocks += MoreBlock.Card(row) } else run += row
        }
        flush()
        return blocks
    }
}
