package com.saudux.waqar.core

import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * D243 key `adhkar`: the order, names and hiding of the eight sections, and inside them the count, hiding,
 * text, source and order of each dhikr, plus the owner's own adhkar. The adhkar file itself is never changed:
 * this is laid over what it releases. A Quran part is never typed by hand, so a dhikr with verses keeps its
 * words. [NONE] is the app as it is.
 */
data class AdhkarPanel(
    /** The sections shown, in order; never empty. */
    val sections: List<AdhkarSection> = AdhkarSection.entries,
    val titles: Map<AdhkarSection, String> = emptyMap(),
    val changes: Map<String, Change> = emptyMap(),
    val order: Map<AdhkarSection, List<String>> = emptyMap(),
    val added: List<AdhkarItem> = emptyList(),
) {
    data class Change(val count: Int? = null, val hidden: Boolean = false, val text: String? = null, val source: String? = null)

    /** [released] (the file's own, in its order) with the panel's changes, its order, and its own adhkar of [section]. */
    fun apply(section: AdhkarSection, released: List<AdhkarItem>): List<AdhkarItem> {
        if (this === NONE) return released
        val all = released.mapNotNull(::changed) + added.filter { AdhkarSection.ofCategory(it.categoryId) == section }
        val wanted = order[section].orEmpty()
        if (wanted.isEmpty()) return all
        val byId = all.associateBy { it.id }
        val listed = wanted.distinct().mapNotNull { byId[it] }
        val ids = listed.mapTo(HashSet()) { it.id }
        return listed + all.filter { it.id !in ids }
    }

    /** One dhikr as the panel shows it; null when the panel hides it. */
    fun changed(item: AdhkarItem): AdhkarItem? {
        val change = changes[item.id] ?: return item
        if (change.hidden) return null
        var shown = item
        change.count?.let { shown = shown.copy(repeatCount = it) }
        val hasQuran = item.quranRef != null || item.segments.orEmpty().any { it.quran != null }
        if (change.text != null && !hasQuran) shown = shown.copy(bodyAr = null, segments = listOf(DhikrSegment(text = change.text)))
        change.source?.let { shown = shown.copy(panelSource = it) }
        return shown
    }

    /** A dhikr by id, the file's or the owner's, as the panel shows it; null when hidden, unknown or not released. */
    fun entry(catalog: AdhkarCatalog, id: String, verifiedQuran: Boolean): AdhkarItem? {
        added.firstOrNull { it.id == id }?.let { return it }
        val own = catalog.entries.firstOrNull { it.id == id }?.takeIf { it.mayPublish(verifiedQuran) } ?: return null
        return changed(own)
    }

    companion object {
        val NONE = AdhkarPanel()
        const val MAX_TITLE = 60
        const val MAX_TEXT = 1500
        const val MAX_SOURCE = 200
        const val MAX_ADDED = 200
        val COUNTS = 1..100

        private val value = PanelValue("adhkar", ::parse, NONE)

        /** What the panel says now. */
        fun now(): AdhkarPanel = value.now()

        private fun section(id: String?): AdhkarSection? = AdhkarSection.entries.firstOrNull { it.id == id }

        /** Each part alone: a bad part is left out, and the rest is used. */
        fun parse(value: JsonElement): AdhkarPanel? {
            val fields = value as? JsonObject ?: return null
            val (sections, titles) = runCatching { sections(fields["sections"]) }.getOrNull() ?: (AdhkarSection.entries to emptyMap<AdhkarSection, String>())
            return AdhkarPanel(
                sections = sections,
                titles = titles,
                changes = runCatching { changes(fields["entries"]) }.getOrNull().orEmpty(),
                order = runCatching { order(fields["order"]) }.getOrNull().orEmpty(),
                added = runCatching { added(fields["added"]) }.getOrNull().orEmpty(),
            )
        }

        /** The listed first, in the listed order, then the others in the app's order; minus the hidden. At least one stays. */
        internal fun sections(value: JsonElement?): Pair<List<AdhkarSection>, Map<AdhkarSection, String>> {
            val list = value as? JsonArray ?: return AdhkarSection.entries to emptyMap()
            val listed = LinkedHashSet<AdhkarSection>()
            val hidden = HashSet<AdhkarSection>()
            val titles = HashMap<AdhkarSection, String>()
            for (item in list) {
                val fields = item as? JsonObject ?: continue
                val section = section(fields.d243Text("id")) ?: continue
                if (!listed.add(section)) continue
                if (fields.d243Flag("hidden") == true) hidden += section
                fields.d243Trimmed("title", MAX_TITLE)?.let { titles[section] = it }
            }
            val shown = (listed + AdhkarSection.entries.filter { it !in listed }).filter { it !in hidden }
            return shown.ifEmpty { AdhkarSection.entries } to titles
        }

        internal fun changes(value: JsonElement?): Map<String, Change> {
            val fields = value as? JsonObject ?: return emptyMap()
            return fields.mapNotNull { (id, item) ->
                val change = item as? JsonObject ?: return@mapNotNull null
                val parsed = Change(
                    count = change.d243Whole("count", COUNTS),
                    hidden = change.d243Flag("hidden") == true,
                    text = change.d243Trimmed("text", MAX_TEXT),
                    source = change.d243Trimmed("source", MAX_SOURCE),
                )
                parsed.takeIf { it != Change() }?.let { id to it }
            }.toMap()
        }

        internal fun order(value: JsonElement?): Map<AdhkarSection, List<String>> {
            val fields = value as? JsonObject ?: return emptyMap()
            return fields.mapNotNull { (id, list) -> section(id)?.let { it to list.d243Strings() } }.filter { it.second.isNotEmpty() }.toMap()
        }

        /** The owner's own adhkar: an id "x-…", a known section, the words, a count and a source; any of them wrong leaves it out. */
        internal fun added(value: JsonElement?): List<AdhkarItem> {
            val list = value as? JsonArray ?: return emptyList()
            val seen = HashSet<String>()
            return list.mapNotNull { item ->
                val fields = item as? JsonObject ?: return@mapNotNull null
                val id = fields.d243Text("id")?.takeIf { PanelReader.ownId("x", it) } ?: return@mapNotNull null
                val section = section(fields.d243Text("section")) ?: return@mapNotNull null
                val text = fields.d243Trimmed("text", MAX_TEXT) ?: return@mapNotNull null
                val count = fields.d243Whole("count", COUNTS) ?: return@mapNotNull null
                val source = fields.d243Trimmed("source", MAX_SOURCE) ?: return@mapNotNull null
                if (!seen.add(id)) return@mapNotNull null
                ownDhikr(id, section, text, count, source)
            }.take(MAX_ADDED)
        }

        /**
         * Shaped like the file's entries so every screen shows it the same way: the owner wrote and approved it on
         * the panel, and its source line is the one the owner typed.
         */
        private fun ownDhikr(id: String, section: AdhkarSection, text: String, count: Int, source: String) = AdhkarItem(
            id = id,
            categoryId = section.categories.first(),
            titleAr = text.take(40),
            segments = listOf(DhikrSegment(text = text)),
            repeatCount = count,
            source = DhikrSource(work = source, author = "", chapterNumber = 0, governmentReference = "", secondaryGovernmentReference = ""),
            review = EditorialReview("approved", "approved", reviewer = "panel", reviewDate = "D243"),
            rights = ContentRights("cleared_for_app_distribution", "https://waqarapp.com"),
            notes = "D243",
            publishApproved = true,
            panelSource = source,
        )
    }
}
