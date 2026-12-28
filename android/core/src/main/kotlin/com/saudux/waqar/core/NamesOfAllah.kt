package com.saudux.waqar.core

import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/** A verse with the name in it. Only its place is stored: the words come from the official mushaf. */
@Serializable
data class NameVerse(val surah: Int, val ayah: Int, val tafsir: String) {
    val key: VerseKey get() = VerseKey(surah, ayah)
}

/** One of the names of Allah (D266). [verses] is empty for a name from the Sunnah, whose hadith waits for the scholar. */
@Serializable
data class NameOfAllah(
    val id: Int,
    val name: String,
    val verses: List<NameVerse> = emptyList(),
    /** A few words quoted from the tafsir of [meaningSurah]:[meaningAyah]. */
    val meaning: String? = null,
    val meaningSurah: Int? = null,
    val meaningAyah: Int? = null,
    val photo: String,
    /** The page's colour under the photo, taken from the photo itself: `#rrggbb`. */
    val tint: String,
    /** How dark the veil over the photo is, so the name reads on it. */
    val veil: Float,
) {
    val tintRgb: Long get() = tint.removePrefix("#").toLong(16)
}

/** What a name's share card says under the name. */
enum class NameCardText(val id: String, private val arabic: String) {
    AYAH("ayah", "الآية"), TAFSIR("tafsir", "الشرح"), BOTH("both", "الآية والشرح"), NONE("none", "بدون");

    val title: String get() = tr(arabic)
    val hasAyah: Boolean get() = this == AYAH || this == BOTH
    val hasTafsir: Boolean get() = this == TAFSIR || this == BOTH

    companion object {
        fun of(id: String): NameCardText = entries.firstOrNull { it.id == id } ?: AYAH
        /** A name with no verse yet has only itself to show. */
        fun choices(name: NameOfAllah): List<NameCardText> = if (name.verses.isEmpty()) listOf(NONE) else entries
    }
}

/**
 * «أسماء الله الحسنى» (D266): the file `Names/waqar_names.json`, the same one the iPhone reads. One name a day,
 * in the file's order, around and around. [reviewed] is false until a scholar has read the list: until then only
 * builds that are not on the store show any of it.
 */
@Serializable
data class NamesOfAllah(
    val reviewed: Boolean,
    val tafsirName: String,
    val firstDay: String,
    val firstName: Int,
    val names: List<NameOfAllah>,
) {
    private fun index(date: LocalDate): Int {
        val start = names.indexOfFirst { it.id == firstName }
        return (start + ChronoUnit.DAYS.between(LocalDate.parse(firstDay), date)).mod(names.size)
    }

    fun ofDay(date: LocalDate): NameOfAllah = names[index(date)]
    fun ofDay(at: Instant, zone: ZoneId): NameOfAllah = ofDay(at.atZone(zone).toLocalDate())

    /** From today's name on, then around to the one before it. */
    fun fromToday(date: LocalDate): List<NameOfAllah> = index(date).let { names.drop(it) + names.take(it) }

    fun daysUntil(name: NameOfAllah, date: LocalDate): Int = (names.indexOf(name) - index(date)).mod(names.size)

    /** «اسم اليوم · الاثنين 19 رجب», «سيكون اسم اليوم غدًا، …», or «سيكون اسم اليوم الخميس 22 رجب، بعد 3 أيام». */
    fun dayText(name: NameOfAllah, date: LocalDate): String {
        val days = daysUntil(name, date)
        val day = HijriDay(date.plusDays(days.toLong())).let { "${it.weekday} ${it.day} ${it.monthName}" }
        return when (days) {
            0 -> tr("اسم اليوم · {}", day)
            1 -> tr("سيكون اسم اليوم غدًا، {}", day)
            else -> tr("سيكون اسم اليوم {}، بعد {}", day, Arabic.days(days))
        }
    }

    /** Names with [text] in them; the forms of alif, ya, waw and ta marbuta count as one letter. */
    fun search(text: String): List<NameOfAllah> = plain(text).let { wanted -> names.filter { wanted in plain(it.name) } }

    companion object {
        const val ASSET = "Names/waqar_names.json"
        private val json = Json { ignoreUnknownKeys = true }

        fun parse(text: String): NamesOfAllah = json.decodeFromString<NamesOfAllah>(text).also { file ->
            require(file.names.isNotEmpty() && file.names.map { it.id }.toSet().size == file.names.size) { "names" }
            require(file.names.any { it.id == file.firstName }) { "first name" }
        }

        internal fun plain(text: String): String = text.trim().filterNot { it in '\u064B'..'\u0652' }.map {
            when (it) { 'أ', 'إ', 'آ', 'ٱ' -> 'ا'; 'ى', 'ئ' -> 'ي'; 'ؤ' -> 'و'; 'ة' -> 'ه'; else -> it }
        }.joinToString("")
    }
}

/** «ذكّرني باسم اليوم»: a daily reminder of the app's own, planned with the panel's ones. */
object NameReminder {
    const val ID = "c-waqar-name"
    val time: java.time.LocalTime = java.time.LocalTime.of(8, 0)
    val reminder: PanelCustomReminder
        get() = PanelCustomReminder(ID, tr("اسم اليوم"), tr("تعرّف على اسم اليوم من أسماء الله الحسنى."), time)
}
