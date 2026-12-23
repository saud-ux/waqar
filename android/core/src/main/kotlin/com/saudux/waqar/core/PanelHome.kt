package com.saudux.waqar.core

import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/** D243: an owner card on Home, drawn like the «يومك» cards. [image] is a `panel-files` path. */
data class HomeOwnerCard(val id: String, val title: String, val body: String, val image: String?, val opens: PanelOpens)

/** D243: one part of Home below the photo, in the panel's order. */
sealed interface HomePart {
    /** One of the app's own parts, by its id in [PanelHome.OWN]. */
    data class Own(val id: String) : HomePart
    /** The announcement's place: right under «يومك», or where «يومك» would be when it is hidden. */
    data object Announcement : HomePart
    data class Card(val card: HomeOwnerCard) : HomePart
}

/** D243: the whole Home below the photo. [shortcuts] are the shortcut tiles, in order. */
data class HomeLayout(val parts: List<HomePart>, val shortcuts: List<String> = PanelHome.SHORTCUTS)

/**
 * D243, `home_sections` extended (docs/backend/app-config/D243-apps.md). Only when the list holds one of the
 * first four ids does it lay out the whole Home; otherwise null, and Home stays as D240 (which reads the last four).
 */
object PanelHome {
    const val KEY = "home_sections"
    /** The app's own parts in its own order. */
    val OWN = listOf("prayer_times", "ramadan", "shortcuts", "title", "friday", "reading", "progress", "verse")
    private val LEADING = OWN.take(4).toSet()
    val SHORTCUTS = listOf("quran", "adhkar", "qibla")
    private val cardId = Regex("card-[a-z0-9-]{1,40}")

    private val memo = PanelKeyMemo(::parse)

    /** The layout of the config now; null keeps Home as it is. */
    fun of(raw: Map<String, JsonElement>): HomeLayout? = memo.of(raw[KEY])

    fun parse(value: JsonElement?): HomeLayout? {
        val list = value as? JsonArray ?: return null
        // The listed ids in order; a null part is hidden (or a card that is not whole).
        val listed = LinkedHashMap<String, HomePart?>()
        var shortcuts = SHORTCUTS
        for (item in list) {
            val fields = item as? JsonObject ?: continue
            val id = PanelRead.text(fields, "id") ?: continue
            if (id in listed) continue
            val hidden = PanelRead.flag(fields, "hidden") == true
            when {
                id in OWN -> {
                    listed[id] = if (hidden) null else HomePart.Own(id)
                    if (id == "shortcuts") shortcuts = shortcutItems(fields["items"])
                }
                cardId.matches(id) -> listed[id] = if (hidden) null else card(id, fields)?.let(HomePart::Card)
            }
        }
        if (listed.keys.none { it in LEADING }) return null
        val order = listed.keys.toList() + OWN.filter { it !in listed }
        val parts = buildList {
            for (id in order) {
                val part = if (id in listed) listed[id] else HomePart.Own(id)
                part?.let(::add)
                if (id == "title") add(HomePart.Announcement)
            }
        }
        return HomeLayout(parts, shortcuts)
    }

    /** The listed tiles in order, at least one; else all three. */
    private fun shortcutItems(value: JsonElement?): List<String> {
        val list = value as? JsonArray ?: return SHORTCUTS
        return list.mapNotNull { PanelRead.string(it) }.filter { it in SHORTCUTS }.distinct().ifEmpty { SHORTCUTS }
    }

    private fun card(id: String, fields: JsonObject): HomeOwnerCard? {
        val title = PanelRead.text(fields, "title")?.trim().orEmpty()
        val body = PanelRead.text(fields, "body")?.trim().orEmpty()
        if (title.length > 60 || body.length > 400 || (title.isEmpty() && body.isEmpty())) return null
        val image = PanelRead.text(fields, "image")?.takeIf(PanelFile::isPath)
        return HomeOwnerCard(id, title, body, image, PanelOpens.of(fields["opens"]))
    }
}
