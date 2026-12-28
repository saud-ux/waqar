package com.saudux.waqar.core

import java.time.LocalDate
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull
import kotlinx.serialization.json.doubleOrNull

/** A small card the owner puts at the top of «يومك» (D240). The person closes it once per [id]. */
data class Announcement(
    val id: String, val title: String, val body: String, val link: String?,
    /** D267: a picture in `panel-files`, and the first and last day it shows, on the phone's own calendar. */
    val image: String? = null, val from: LocalDate? = null, val until: LocalDate? = null,
) {
    fun isOn(day: LocalDate): Boolean = (from == null || day >= from) && (until == null || day <= until)
}

/**
 * One adhan sound in the person's list (D242): one of the app's own when [file] is null, or a muezzin the
 * owner added on the panel, kept in the bucket «adhan-sounds» as [file]. A null [name] keeps the app's own.
 */
data class PanelAdhanSound(val id: String, val name: String? = null, val file: String? = null, val seconds: Double = 0.0) {
    val isOwn: Boolean get() = file == null
}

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
    /** D242: the adhan sounds to offer, in order; the app's own three when the key is missing or bad. */
    val adhanSounds: List<PanelAdhanSound> = ADHAN_SOUNDS,
    /** D243: every key as the server sent it, so each area of the panel reads its own key in its own file. */
    val raw: Map<String, JsonElement> = emptyMap(),
) {
    fun isOn(feature: String): Boolean = features[feature] != false

    companion object {
        /** The «يومك» cards in the app's own order. */
        val HOME_SECTIONS = listOf("friday", "reading", "progress", "verse")
        const val RAMADAN_HOME_CARD = "ramadan_home_card"
        const val VERSE_SHARE = "verse_share"
        const val MORE_SHARE_CARDS = "more_share_cards"
        val FEATURES = setOf(RAMADAN_HOME_CARD, VERSE_SHARE, MORE_SHARE_CARDS)
        const val WORDS_PER_LANGUAGE = 2000
        /** D242: the app's own adhan sounds in its own order: the two clips and the system sound. */
        val OWN_ADHAN_SOUNDS = listOf("first", "second", "system")
        val ADHAN_SOUNDS = OWN_ADHAN_SOUNDS.map { PanelAdhanSound(it) }
        const val MAX_ADHAN_SOUNDS = 12
        val DEFAULT = AppConfig()

        private val announcementId = Regex("[A-Za-z0-9._-]{1,64}")
        private val safeLink = Regex("https://[A-Za-z0-9.-]+(:[0-9]{1,5})?([/?#][^\\s]*)?")
        private val adhanId = Regex("[a-z0-9-]{1,40}")
        /** No slashes: the file name is also the name on the phone. */
        private val adhanFile = Regex("[A-Za-z0-9._-]{1,80}\\.wav")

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
                strings = withNames(values["strings"]?.let { runCatching { strings(it) }.getOrNull() }.orEmpty(), PanelNames.words(values[PanelNames.KEY])),
                adhanSounds = values["adhan_sounds"]?.let { runCatching { adhanSounds(it) }.getOrNull() } ?: ADHAN_SOUNDS,
                raw = values,
            )
        }

        /** D267: the Arabic words of the names' pages, set on their own tab; a word in the row `strings` wins. */
        private fun withNames(strings: Map<String, Map<String, String>>, names: Map<String, String>): Map<String, Map<String, String>> =
            if (names.isEmpty()) strings else strings + ("ar" to names + strings["ar"].orEmpty())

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
            fun day(name: String) = fields.text(name)?.let { runCatching { LocalDate.parse(it) }.getOrNull() }
            return Announcement(id, title, body, link, fields.text("image")?.takeIf(PanelFile::isPath), day("from"), day("until"))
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

        /**
         * D242: the listed sounds first, in the listed order, then the app's own not listed, in its order; minus
         * the hidden; at most 12. A new sound needs a name, its own file and 0 < seconds <= 30, or it is left out.
         * Nothing left at all is a mistake on the panel: the app's own list.
         */
        internal fun adhanSounds(value: JsonElement): List<PanelAdhanSound> {
            val list = value as? JsonArray ?: return ADHAN_SOUNDS
            // A null value is a hidden sound: it is not shown, and the app's own is not added after.
            val listed = LinkedHashMap<String, PanelAdhanSound?>()
            val files = HashSet<String>()
            for (item in list) {
                val fields = item as? JsonObject ?: continue
                val id = fields.text("id") ?: continue
                if (id in listed) continue
                val hidden = fields.flag("hidden") == true
                val name = fields.text("name")?.trim()?.takeIf { it.isNotEmpty() && it.length <= 40 }
                if (id in OWN_ADHAN_SOUNDS) {
                    listed[id] = if (hidden) null else PanelAdhanSound(id, name)
                    continue
                }
                if (!adhanId.matches(id)) continue
                if (hidden) { listed[id] = null; continue }
                val file = fields.text("file")?.takeIf { adhanFile.matches(it) } ?: continue
                val seconds = fields.number("seconds")?.takeIf { it > 0 && it <= 30 } ?: continue
                if (name == null || !files.add(file)) continue
                listed[id] = PanelAdhanSound(id, name, file, seconds)
            }
            val sounds = listed.values.filterNotNull() + ADHAN_SOUNDS.filter { it.id !in listed }
            return sounds.take(MAX_ADHAN_SOUNDS).ifEmpty { ADHAN_SOUNDS }
        }

        /** Never a surah name, never empty or long, and the same number of `{}` as the app's own word. */
        fun acceptsWord(key: String, word: String): Boolean =
            key.isNotBlank() && !key.startsWith("surah.") && word.isNotBlank() && word.length <= 300 &&
                Words.slotCount(key) == Words.slotCount(word)

        private fun JsonObject.text(name: String): String? = (this[name] as? JsonPrimitive)?.takeIf { it.isString }?.content
        private fun JsonObject.number(name: String): Double? = (this[name] as? JsonPrimitive)?.takeIf { !it.isString }?.doubleOrNull
        private fun JsonObject.flag(name: String): Boolean? = (this[name] as? JsonPrimitive)?.takeIf { !it.isString }?.booleanOrNull
    }
}
