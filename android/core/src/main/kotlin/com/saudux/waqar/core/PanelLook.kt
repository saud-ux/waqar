package com.saudux.waqar.core

import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.doubleOrNull

/**
 * D267 `look`: how the app looks beyond the four colours of `colors`, for every page at once or one page alone.
 * `{"colors": {"light": {"card": "#FFFFFF", "#2B5A3C": "#203A5C"}, "dark": {…}, "olive": {…}, "all": {…}},
 * "corners": 0–2, "text": {"all": 1, "home": 1.1}, "size": {"home": 0.95}, "hide": ["home.bell", …],
 * "new": ["widgets", "badr"]}`.
 * Every field alone; one that is missing or not this shape leaves the app as it is. The page of the mushaf being read
 * takes nothing from here.
 */
data class PanelLook(
    /** The look («light», «dark», «olive», «all») → the app's own colour → the owner's, as 0xRRGGBB. */
    val colors: Map<String, Map<Long, Long>> = emptyMap(),
    /** Times every rounded corner: 0 is square, 1 the app's own. */
    val corners: Float = 1f,
    val text: Map<String, Float> = emptyMap(),
    val size: Map<String, Float> = emptyMap(),
    /** The small parts that are taken away: a [Part]'s id. */
    val hidden: Set<String> = emptySet(),
    /** What carries «جديد»: ids of reciters and of rows in «المزيد»; null is the app's own choice. */
    val new: Set<String>? = null,
) {
    fun isNew(id: String, own: Boolean): Boolean = new?.contains(id) ?: own

    fun shows(part: Part): Boolean = part.id !in hidden

    /** The text of [page], beside the phone's own text size. */
    fun text(page: String): Float = ((text[ALL] ?: 1f) * (text[page] ?: 1f)).coerceIn(TEXT)
    /** Everything on [page]: spaces, icons, cards and text together. */
    fun size(page: String): Float = ((size[ALL] ?: 1f) * (size[page] ?: 1f)).coerceIn(SIZE)

    fun color(own: Long, look: String?): Long =
        if (colors.isEmpty()) own else look?.let { colors[it]?.get(own) } ?: colors[ALL]?.get(own) ?: own

    /** The small things a page can do without; what a page is for is not here. */
    enum class Part(val id: String) {
        HOME_BRAND("home.brand"), HOME_BELL("home.bell"), HOME_HIJRI("home.hijri"),
        HOME_SUNRISE("home.sunrise"), HOME_LEAF("home.leaf"), HOME_FIRST_LOGO("home.first_logo"),
        DUA_LISTEN("dua.listen"), DUA_COPY("dua.copy"), DUA_SHARE("dua.share"),
        QURAN_MARKS("quran.marks"), QURAN_KHATMA("quran.khatma"),
        READER_LISTEN("reader.listen"), READER_SEARCH("reader.search"), VERSE_LISTEN("verse.listen"), VERSE_COPY("verse.copy"),
        SLEEP_TIMER("listening.sleep"), MORE_VERSION("more.version"),
        SHARE_SNAPCHAT("share.snapchat"), SHARE_INSTAGRAM("share.instagram"),
        QIBLA_FACTS("qibla.facts"), QIBLA_CITY("qibla.city"), UMRAH_PHOTO("umrah.photo"),
    }

    companion object {
        const val KEY = "look"
        const val ALL = "all"
        const val LIGHT = "light"
        const val DARK = "dark"
        const val OLIVE = "olive"
        /** The pages `text` and `size` know; the mushaf being read is not one. */
        val PAGES = listOf("home", "quran", "listening", "adhkar", "qibla", "more", "prayer", "settings", "ramadan", "umrah",
            "calendar", "share", "names", "widgets")
        val TEXT = 0.8f..1.4f
        val SIZE = 0.85f..1.2f
        private const val MAX_COLORS = 200
        val NONE = PanelLook()

        /** The central colours by name, as the app draws them in the light, charcoal and olive looks. */
        val TOKENS: Map<String, Triple<Long, Long, Long>> = mapOf(
            "page" to Triple(0xF5F0E8, 0x121110, 0x1C2620), "card" to Triple(0xFFFAF3, 0x1C1A17, 0x252F28),
            "ink" to Triple(0x25372B, 0xEEE8DF, 0xF1EBDD), "muted" to Triple(0x6B6459, 0xABA294, 0xB3AE9C),
            "accent" to Triple(0x254D32, 0xD9B56E, 0xD9B56E), "on_accent" to Triple(0xFFF9EE, 0x1A1407, 0x1C2620),
            "gold" to Triple(0xB5873F, 0xD9B56E, 0xD9B56E), "soft" to Triple(0xE1E5D5, 0x2A2620, 0x2F3A31),
            "track" to Triple(0xE7DFD1, 0x2B2722, 0x2E382F), "hero_top" to Triple(0x2B5A3C, 0x3A3226, 0x33402F),
            "hero_bottom" to Triple(0x183F29, 0x1E1B17, 0x18221C), "gold_soft" to Triple(0xF3EAD6, 0x3A3226, 0x33402F),
            "gold_ink" to Triple(0x6E5530, 0xE3C995, 0xE3C995), "chip" to Triple(0xEFE8DB, 0x24211D, 0x29332B),
        )
        private val hex = Regex("#([0-9A-Fa-f]{6})")

        fun parse(value: JsonElement?): PanelLook {
            val f = value as? JsonObject ?: return NONE
            return PanelLook(
                colors = listOf(LIGHT, DARK, OLIVE, ALL).mapNotNull { look -> colors(look, (f["colors"] as? JsonObject)?.get(look))?.let { look to it } }.toMap(),
                corners = number(f["corners"])?.takeIf { it in 0f..2f } ?: 1f,
                text = scales(f["text"], TEXT), size = scales(f["size"], SIZE),
                hidden = (f["hide"] as? JsonArray).orEmpty().mapNotNull(PanelRead::string).filter { id -> Part.entries.any { it.id == id } }.toSet(),
                new = (f["new"] as? JsonArray)?.mapNotNull(PanelRead::string)?.toSet(),
            )
        }

        /**
         * One look's colours. When the words on the page or on a card would be hard to read (ink under 4.5:1, the
         * quieter words under 3:1), the whole look keeps the app's own.
         */
        private fun colors(look: String, value: JsonElement?): Map<Long, Long>? {
            val fields = value as? JsonObject ?: return null
            val own: (String) -> Long? = { name ->
                TOKENS[name]?.let { when (look) { LIGHT -> it.first; DARK -> it.second; OLIVE -> it.third; else -> null } }
            }
            val new = fields.entries.take(MAX_COLORS).mapNotNull { (name, color) ->
                val from = own(name) ?: rgb(name) ?: return@mapNotNull null
                PanelRead.string(color)?.let(::rgb)?.let { from to it }
            }.toMap()
            if (new.isEmpty()) return null
            val looks = if (look == ALL) listOf<(Triple<Long, Long, Long>) -> Long>({ it.first }, { it.second }, { it.third })
            else listOf { t -> when (look) { LIGHT -> t.first; DARK -> t.second; else -> t.third } }
            val readable = looks.all { of ->
                fun shown(name: String) = of(TOKENS.getValue(name)).let { new[it] ?: it }
                listOf("page", "card").all { ground ->
                    PanelColors.contrast(shown("ink"), shown(ground)) >= 4.5 && PanelColors.contrast(shown("muted"), shown(ground)) >= 3.0
                } && PanelColors.contrast(shown("on_accent"), shown("accent")) >= 4.5
            }
            return new.takeIf { readable }
        }

        private fun rgb(text: String): Long? = hex.matchEntire(text)?.groupValues?.get(1)?.toLong(16)
        private fun number(value: JsonElement?): Float? = (value as? JsonPrimitive)?.takeIf { !it.isString }?.doubleOrNull?.toFloat()
        private fun scales(value: JsonElement?, range: ClosedFloatingPointRange<Float>): Map<String, Float> =
            (value as? JsonObject).orEmpty().mapNotNull { (page, scale) ->
                number(scale)?.takeIf { (page == ALL || page in PAGES) && it in range }?.let { page to it }
            }.toMap()
    }
}
