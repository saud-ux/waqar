package com.saudux.waqar.core

import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/**
 * D243 key `occasions`: the fixed Hijri days the calendar marks. The app's six can be renamed, moved or
 * hidden by id; the owner adds others as "o-…" with a title, a month and a day. [days] is month × 100 + day.
 */
data class OccasionsPanel(val days: Map<Int, Occasion>) {
    /** [own] is the app's Arabic word (shown through tr()); [title] is the owner's, shown as written. */
    data class Occasion(val id: String, val own: String? = null, val title: String? = null) {
        val shown: String? get() = title ?: own?.let { tr(it) }
    }

    fun name(month: Int, day: Int): String? = days[month * 100 + day]?.shown

    companion object {
        /** The app's own, by id, at their own days. */
        internal val OWN = listOf(
            Triple("hijri_new_year", 101, "رأس السنة الهجرية"), Triple("ashura", 110, "يوم عاشوراء"),
            Triple("ramadan_start", 901, "بداية شهر رمضان"), Triple("eid_al_fitr", 1001, "عيد الفطر"),
            Triple("arafah", 1209, "يوم عرفة"), Triple("eid_al_adha", 1210, "عيد الأضحى"),
        )
        const val MAX_ADDED = 60
        const val MAX_TITLE = 60

        val NONE = OccasionsPanel(OWN.associate { (id, day, arabic) -> day to Occasion(id, own = arabic) })

        private val value = PanelValue("occasions", ::parse, NONE)

        fun now(): OccasionsPanel = value.now()

        /** A bad item is left out; two on one day keep the first. */
        fun parse(value: JsonElement): OccasionsPanel? {
            val list = value as? JsonArray ?: return null
            val own = OWN.associate { (id, day, arabic) -> id to (day to arabic) }
            val placed = LinkedHashMap<String, Pair<Int, Occasion>>()
            for ((id, at) in own) placed[id] = at.first to Occasion(id, own = at.second)
            val seen = HashSet<String>()
            var added = 0
            for (item in list) {
                val fields = item as? JsonObject ?: continue
                val id = fields.d243Text("id") ?: continue
                if (!seen.add(id)) continue
                val title = fields.d243Trimmed("title", MAX_TITLE)
                val month = fields.d243Whole("month", 1..12)
                val day = fields.d243Whole("day", 1..30)
                val date = if (month != null && day != null) month * 100 + day else null
                val hidden = fields.d243Flag("hidden") == true
                val builtIn = own[id]
                if (builtIn != null) {
                    if (hidden) { placed -= id; continue }
                    placed[id] = (date ?: builtIn.first) to Occasion(id, own = builtIn.second, title = title)
                    continue
                }
                if (hidden || !PanelReader.ownId("o", id) || title == null || date == null || added >= MAX_ADDED) continue
                added++
                placed[id] = date to Occasion(id, title = title)
            }
            val days = LinkedHashMap<Int, Occasion>()
            for ((date, occasion) in placed.values) days.putIfAbsent(date, occasion)
            return OccasionsPanel(days)
        }
    }
}
