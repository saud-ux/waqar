package com.saudux.waqar.core

import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull

/** D243: the app's own places a panel item can open (docs/backend/app-config/D243-apps.md, `opens`). */
enum class PanelPlace(val id: String) {
    QURAN("quran"),
    ADHKAR("adhkar"),
    QIBLA("qibla"),
    PRAYER_TIMES("prayer_times"),
    RAMADAN("ramadan"),
    UMRAH("umrah"),
    SHARE_CARDS("share_cards"),
    NOTIFICATIONS("notifications"),
    ADHAN_SOUND("adhan_sound"),
    CALENDAR("calendar"),
    // D267
    WIDGETS("widgets"),
    LOCATION("location"),
    NAMES("names"),
}

/** D243: where a tap on a Home card, a More link row, a page button or the announcement goes. Unknown → [None]. */
sealed interface PanelOpens {
    data object None : PanelOpens
    data class Place(val place: PanelPlace) : PanelOpens
    /** `page:<id>`, one of the owner's pages. */
    data class Page(val id: String) : PanelOpens
    /** D267: one of the app's own links, such as `waqar://quran/page/293` or `waqar://adhkar/evening`. */
    data class App(val link: DeepLink) : PanelOpens
    /** An `https://` address, checked as D240's announcement link. */
    data class Link(val url: String) : PanelOpens

    companion object {
        private val pageId = Regex("[a-z0-9-]{1,40}")
        private val safeLink = Regex("https://[A-Za-z0-9.-]+(:[0-9]{1,5})?([/?#][^\\s]*)?")

        fun parse(value: String?): PanelOpens {
            val text = value?.trim() ?: return None
            PanelPlace.entries.firstOrNull { it.id == text }?.let { return Place(it) }
            if (text.startsWith("page:")) return text.removePrefix("page:").takeIf { pageId.matches(it) }?.let(::Page) ?: None
            if (text.startsWith("waqar://")) return DeepLink.parse(text)?.let(::App) ?: None
            if (text.length <= 500 && safeLink.matches(text)) return Link(text)
            return None
        }

        /** A JSON string, or [None] for anything else. */
        fun of(element: JsonElement?): PanelOpens = parse(PanelRead.string(element))
    }
}

/** D243: false when a tap would open nothing now, so the item shows no button or arrow. */
fun AppConfig.canOpen(opens: PanelOpens?): Boolean = when (opens) {
    null, PanelOpens.None -> false
    is PanelOpens.Link, is PanelOpens.App -> true
    is PanelOpens.Page -> PanelPages.find(raw, opens.id) != null
    is PanelOpens.Place -> when (opens.place) {
        PanelPlace.RAMADAN -> allows(PanelFeatures.RAMADAN)
        PanelPlace.UMRAH -> allows(PanelFeatures.UMRAH)
        PanelPlace.SHARE_CARDS -> allows(PanelFeatures.SHARE_CARDS)
        else -> true
    }
}

/** D243: a file in the public bucket `panel-files` (images for now). */
object PanelFile {
    const val BASE_URL = "https://oirphxkoynjmqwaloexa.supabase.co/storage/v1/object/public/panel-files/"
    const val MAX_IMAGE_BYTES = 5 * 1024 * 1024
    private val path = Regex("[A-Za-z0-9._/-]{1,120}")

    fun isPath(value: String?): Boolean = value != null && path.matches(value) && ".." !in value

    fun url(path: String): String = BASE_URL + path

    /** The name on the phone: one file per path, with no folders. `~` is never in a path, so names cannot meet. */
    fun storedName(path: String): String = path.replace('/', '~')

    /** jpeg, png or webp by their first bytes, and not too large. */
    fun isImage(bytes: ByteArray): Boolean {
        if (bytes.size < 12 || bytes.size > MAX_IMAGE_BYTES) return false
        fun at(index: Int) = bytes[index].toInt() and 0xFF
        val jpeg = at(0) == 0xFF && at(1) == 0xD8 && at(2) == 0xFF
        val png = at(0) == 0x89 && at(1) == 0x50 && at(2) == 0x4E && at(3) == 0x47
        val webp = String(bytes, 0, 4, Charsets.US_ASCII) == "RIFF" && String(bytes, 8, 4, Charsets.US_ASCII) == "WEBP"
        return jpeg || png || webp
    }
}

/** D243: the last answer of a parse, so a screen drawn again does not read the same value again. */
internal class PanelKeyMemo<T>(private val parse: (JsonElement?) -> T) {
    private var element: JsonElement? = null
    private var value: T? = null
    private var has = false

    @Synchronized
    @Suppress("UNCHECKED_CAST")
    fun of(element: JsonElement?): T {
        if (has && element === this.element) return value as T
        val parsed = parse(element)
        this.element = element
        value = parsed
        has = true
        return parsed
    }
}

/** D243: reading one field of a panel value; anything not of the agreed type is null. Shared by the D243 keys. */
internal object PanelRead {
    fun string(element: JsonElement?): String? = (element as? JsonPrimitive)?.takeIf { it.isString }?.content

    fun text(fields: JsonObject, name: String): String? = string(fields[name])

    fun flag(fields: JsonObject, name: String): Boolean? = (fields[name] as? JsonPrimitive)?.takeIf { !it.isString }?.booleanOrNull

    /** A trimmed text of 1 to [limit] characters, or null. */
    fun words(fields: JsonObject, name: String, limit: Int): String? = text(fields, name)?.trim()?.takeIf { it.isNotEmpty() && it.length <= limit }
}
