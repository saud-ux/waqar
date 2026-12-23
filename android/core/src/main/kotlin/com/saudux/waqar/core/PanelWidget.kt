package com.saudux.waqar.core

import kotlin.math.floor
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.doubleOrNull

/**
 * D243 `panel_widget`: what the widget «من وقار» draws, kept in the widgets' snapshot. Texts as written.
 * [image] is the panel file's path; the widget draws it once the file is on the phone.
 */
@Serializable
data class PanelWidget(
    val style: String, val title: String = "", val body: String = "", val number: String? = null, val image: String? = null, val opens: String = "none",
) {
    /** Where a tap goes: a `waqar://` place the widgets know, an `https://` page, or Home. */
    val link: String get() = when {
        opens.startsWith("https://") -> opens
        else -> PanelWidgets.places[opens] ?: DeepLink.Tab(WaqarTab.HOME).url
    }

    companion object {
        const val PHOTO_TEXT = "photo_text"
        const val BIG_TEXT = "big_text"
        const val NUMBER_TITLE = "number_title"
    }
}

object PanelWidgets {
    const val KEY = "panel_widget"
    private val styles = setOf(PanelWidget.PHOTO_TEXT, PanelWidget.BIG_TEXT, PanelWidget.NUMBER_TITLE)
    private val path = Regex("[A-Za-z0-9._/-]{1,120}")
    private val safeLink = Regex("https://[A-Za-z0-9.-]+(:[0-9]{1,5})?([/?#][^\\s]*)?")
    private val page = Regex("page:[a-z0-9-]{1,40}")
    private val targets = setOf(
        "none", "quran", "adhkar", "qibla", "prayer_times", "ramadan", "umrah", "share_cards", "wallet_cards",
        "notifications", "adhan_sound", "calendar",
    )

    /** The `opens` values a widget can reach without the app's own pages; the rest open Home. */
    internal val places = mapOf(
        "quran" to DeepLink.Tab(WaqarTab.QURAN).url, "adhkar" to DeepLink.Tab(WaqarTab.ADHKAR).url,
        "qibla" to DeepLink.Tab(WaqarTab.QIBLA).url, "prayer_times" to DeepLink.PrayerTimes.url,
    )

    /** Null (the daily verse) when the key is missing or not the shape: a style, and a title or a body. */
    fun parse(value: JsonElement?): PanelWidget? {
        val f = value as? JsonObject ?: return null
        val style = f.text("style")?.takeIf { it in styles } ?: return null
        val title = f.text("title")?.trim().orEmpty().takeIf { it.length <= 60 } ?: return null
        val body = f.text("body")?.trim().orEmpty().takeIf { it.length <= 400 } ?: return null
        if (title.isEmpty() && body.isEmpty()) return null
        val number = when (val n = f["number"] as? JsonPrimitive) {
            null -> null
            else -> if (n.isString) n.content.trim() else n.doubleOrNull?.let { if (it == floor(it) && kotlin.math.abs(it) < 1e12) it.toLong().toString() else it.toString() }
        }?.takeIf { it.isNotEmpty() && it.length <= 12 }
        if (style == PanelWidget.NUMBER_TITLE && number == null) return null
        val image = f.text("image")?.takeIf { path.matches(it) && ".." !in it && !it.startsWith("/") }
        val opens = f.text("opens")?.trim()?.takeIf { it in targets || page.matches(it) || (it.length <= 500 && safeLink.matches(it)) } ?: "none"
        return PanelWidget(style, title, body, number, image, opens)
    }

    private fun JsonObject.text(name: String): String? = (this[name] as? JsonPrimitive)?.takeIf { it.isString }?.content
}
