package com.saudux.waqar.core

import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull

/** A small card the owner puts at the top of «يومك» (D240). The person closes it once per [id]. */
data class Announcement(val id: String, val title: String, val body: String, val link: String?)

/**
 * The settings the control panel changes without an update (D240, docs/backend/app-config/app_config.sql).
 * [DEFAULT] is the app exactly as without the panel. Each key is read alone: a bad value in one leaves the
 * others, and a key that is missing or not the agreed shape keeps its default.
 */
data class AppConfig(
    /** The «يومك» cards to show, in order. */
    val homeSections: List<String> = HOME_SECTIONS,
    val announcement: Announcement? = null,
    /** Only the switches that are off matter: a missing one is on. */
    val features: Map<String, Boolean> = emptyMap(),
    /** Language code → Arabic key → the owner's word. */
    val strings: Map<String, Map<String, String>> = emptyMap(),
) {
    fun isOn(feature: String): Boolean = features[feature] != false

    companion object {
        /** The «يومك» cards in the app's own order. */
        val HOME_SECTIONS = listOf("friday", "reading", "progress", "verse")
        const val RAMADAN_HOME_CARD = "ramadan_home_card"
        const val VERSE_SHARE = "verse_share"
        const val MORE_SHARE_CARDS = "more_share_cards"
        val FEATURES = setOf(RAMADAN_HOME_CARD, VERSE_SHARE, MORE_SHARE_CARDS)
        const val WORDS_PER_LANGUAGE = 500
        val DEFAULT = AppConfig()

        private val announcementId = Regex("[A-Za-z0-9._-]{1,64}")
        private val safeLink = Regex("https://[A-Za-z0-9.-]+(:[0-9]{1,5})?([/?#][^\\s]*)?")

        /** The rows `[{"key": …, "value": …}]` as the server sends them; null when the answer is not that list. */
        fun parse(data: String): AppConfig? {
            val rows = runCatching { Json.parseToJsonElement(data) }.getOrNull() as? JsonArray ?: return null
            val values = rows.mapNotNull { row ->
                val fields = row as? JsonObject ?: return@mapNotNull null
                val key = fields.text("key") ?: return@mapNotNull null
                fields["value"]?.let { key to it }
            }.toMap()
            return AppConfig(
                homeSections = values["home_sections"]?.let { runCatching { sections(it) }.getOrNull() } ?: HOME_SECTIONS,
                announcement = values["announcement"]?.let { runCatching { announcement(it) }.getOrNull() },
                features = values["features"]?.let { runCatching { features(it) }.getOrNull() }.orEmpty(),
                strings = values["strings"]?.let { runCatching { strings(it) }.getOrNull() }.orEmpty(),
            )
        }

        /** The listed cards first, in the listed order, then the others in the app's order; minus the hidden. */
        internal fun sections(value: JsonElement): List<String> {
            val list = value as? JsonArray ?: return HOME_SECTIONS
            val listed = LinkedHashSet<String>()
            val hidden = HashSet<String>()
            for (item in list) {
                val fields = item as? JsonObject ?: continue
                val id = fields.text("id") ?: continue
                if (id !in HOME_SECTIONS || !listed.add(id)) continue
                if (fields.flag("hidden") == true) hidden += id
            }
            return (listed + HOME_SECTIONS.filter { it !in listed }).filter { it !in hidden }
        }

        internal fun announcement(value: JsonElement): Announcement? {
            val fields = value as? JsonObject ?: return null
            if (fields.flag("active") != true) return null
            val id = fields.text("id")?.trim()?.takeIf { announcementId.matches(it) } ?: return null
            val title = fields.text("title")?.trim().orEmpty()
            val body = fields.text("body")?.trim().orEmpty()
            if (title.length > 80 || body.length > 400 || (title.isEmpty() && body.isEmpty())) return null
            val link = fields.text("link")?.trim()?.takeIf { it.length <= 500 && safeLink.matches(it) }
            return Announcement(id, title, body, link)
        }

        internal fun features(value: JsonElement): Map<String, Boolean> {
            val fields = value as? JsonObject ?: return emptyMap()
            return fields.filterKeys { it in FEATURES }.mapNotNull { (name, _) -> fields.flag(name)?.let { name to it } }.toMap()
        }

        internal fun strings(value: JsonElement): Map<String, Map<String, String>> {
            val fields = value as? JsonObject ?: return emptyMap()
            return Language.entries.mapNotNull { language ->
                val words = fields[language.code] as? JsonObject ?: return@mapNotNull null
                val accepted = words.entries.asSequence()
                    .mapNotNull { (key, word) -> (word as? JsonPrimitive)?.takeIf { it.isString }?.content?.let { key to it } }
                    .filter { (key, word) -> acceptsWord(key, word) }
                    .take(WORDS_PER_LANGUAGE).toMap()
                accepted.takeIf { it.isNotEmpty() }?.let { language.code to it }
            }.toMap()
        }

        /** Never a surah name, never empty or long, and the same number of `{}` as the app's own word. */
        fun acceptsWord(key: String, word: String): Boolean =
            key.isNotBlank() && !key.startsWith("surah.") && word.isNotBlank() && word.length <= 300 &&
                Words.slotCount(key) == Words.slotCount(word)

        private fun JsonObject.text(name: String): String? = (this[name] as? JsonPrimitive)?.takeIf { it.isString }?.content
        private fun JsonObject.flag(name: String): Boolean? = (this[name] as? JsonPrimitive)?.takeIf { !it.isString }?.booleanOrNull
    }
}
