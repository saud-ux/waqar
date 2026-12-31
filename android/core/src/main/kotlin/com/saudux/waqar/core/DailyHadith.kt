package com.saudux.waqar.core

import java.time.DayOfWeek
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject

/** A hadith as HadeethEnc published it: [intro] + [quote] + [after] is the whole of it. */
@Serializable
data class Hadith(
    val id: Int, val title: String,
    /** The narrator's words before the quotation; empty when the hadith is not one quotation. */
    val intro: String, val quote: String, val after: String,
    val attribution: String, val grade: String, val explanation: String, val hints: List<String>, val reference: String,
    /** Places in [DailyHadith.topics]. */
    val topics: List<Int>,
) {
    val link: String get() = "https://hadeethenc.com/ar/browse/hadith/$id"
    /** Whether a card on Home has the room for all of it; a longer one is opened to be read, never cut. */
    val fitsCard: Boolean get() = quote.length <= 330
    /** The size of its letters on the card. */
    val cardSize: Float get() = when { quote.length <= 110 -> 23f; quote.length <= 190 -> 21f; quote.length <= 260 -> 19f; else -> 17.5f }
}

/**
 * «حديث اليوم» (D289): the file `Hadith/waqar_hadiths.json`, the same one the iPhone reads. A day of the Hijri year with its
 * own hadith has it, then Fridays take theirs in turn, and every other day the general list, around and around.
 */
@Serializable
data class DailyHadith(
    val reviewed: Boolean, val firstDay: String, val topics: List<String>, val general: List<Int>, val friday: List<Int>,
    /** Hijri "month-day" to the hadith's id. */
    val days: Map<String, Int>, val hadiths: List<Hadith>,
) {
    fun hadith(id: Int): Hadith? = hadiths.firstOrNull { it.id == id }

    fun ofDay(date: LocalDate): Hadith {
        val hijri = HijriDay(date)
        val number = ChronoUnit.DAYS.between(LocalDate.parse(firstDay), date)
        val id = days["${hijri.month}-${hijri.day}"]
            ?: if (date.dayOfWeek == DayOfWeek.FRIDAY) friday[Math.floorDiv(number, 7L).mod(friday.size)] else general[number.mod(general.size)]
        return hadith(id) ?: hadiths.first()
    }
    fun ofDay(at: Instant, zone: ZoneId): Hadith = ofDay(at.atZone(zone).toLocalDate())

    /** Those of one [topic], or all, that have [text] in their words or title; marks and the forms of letters do not count. */
    fun search(text: String, topic: Int?): List<Hadith> {
        val wanted = NamesOfAllah.plain(text)
        return hadiths.filter { (topic == null || topic in it.topics) && (wanted.isEmpty() || wanted in NamesOfAllah.plain(it.title) || wanted in NamesOfAllah.plain(it.quote)) }
    }

    companion object {
        const val ASSET = "Hadith/waqar_hadiths.json"
        private val json = Json { ignoreUnknownKeys = true }

        /** A file with a day that has no hadith is refused whole. */
        fun parse(text: String): DailyHadith = json.decodeFromString<DailyHadith>(text).also { list ->
            val known = list.hadiths.map { it.id }.toSet()
            require(known.size == list.hadiths.size && list.general.isNotEmpty() && list.friday.isNotEmpty())
            require(known.containsAll(list.general) && known.containsAll(list.friday) && known.containsAll(list.days.values))
            LocalDate.parse(list.firstDay)
        }
    }
}

/** The panel's row `hadith_of_the_day`, every field optional: `{"visible": true, "home": true}`. */
data class PanelHadith(val visible: Boolean? = null, val onHome: Boolean = true) {
    companion object {
        const val KEY = "hadith_of_the_day"
        fun parse(value: JsonElement?): PanelHadith =
            (value as? JsonObject)?.let { PanelHadith(PanelRead.flag(it, "visible"), PanelRead.flag(it, "home") ?: true) } ?: PanelHadith()
    }
}
