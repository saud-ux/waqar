package com.saudux.waqar.core

import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import java.time.temporal.ChronoUnit
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.floatOrNull

/** A verse with the name in it. Only its place is stored: the words come from the official mushaf. */
@Serializable
data class NameVerse(val surah: Int, val ayah: Int, val tafsir: String = "") {
    val key: VerseKey get() = VerseKey(surah, ayah)
}

/** One of the names of Allah (D266). [verses] is empty for a name from the Sunnah, whose hadith waits for the scholar. */
@Serializable
data class NameOfAllah(
    val id: Int,
    val name: String,
    /** How the name is said, in Latin letters, for people who do not read Arabic (D268). */
    val latin: String? = null,
    val verses: List<NameVerse> = emptyList(),
    /** A few words quoted from the tafsir of [meaningSurah]:[meaningAyah]. */
    val meaning: String? = null,
    val meaningSurah: Int? = null,
    val meaningAyah: Int? = null,
    /** Where the meaning is from when it is not a verse of the list, as the owner wrote it (D267). */
    val meaningSource: String? = null,
    /** The app's own photo, `Names/<photo>.webp`; empty for a name added on the panel. */
    val photo: String = "",
    /** D267: the owner's photo in the bucket `panel-files`, in place of [photo]. */
    val image: String? = null,
    /** The page's colour under the photo, taken from the photo itself: `#rrggbb`. */
    val tint: String = "#0d1a15",
    /** How dark the veil over the photo is, so the name reads on it. */
    val veil: Float = 0.3f,
    /** The evidence of a name from the Sunnah, and where it is from; both come from the scholar (D267). */
    val hadith: String? = null,
    val hadithSource: String? = null,
    val hadithGrade: String? = null,
    val hadithUrl: String? = null,
    /** D281: the site [meaning] is published on and its page. With a source, the meaning is the whole published explanation. */
    val source: String? = null,
    val url: String? = null,
    /** The names that the source explains together with this one, in the same words. */
    val meaningSharedWith: List<String> = emptyList(),
    val hidden: Boolean = false,
) {
    /** A few words that fit under the name; a whole published explanation has its own card ([explanation]). */
    val shortMeaning: String? get() = meaning?.takeIf { source == null }
    /** With who related it, as they stand on the card. */
    val hadithFitsCard: Boolean get() = (hadith?.length ?: 0) + (hadithSource?.length ?: 0) <= 1000
    val explanation: String? get() = meaning?.takeIf { source != null }

    /** The shortest of its verses, given [length] of each: what a small place such as a widget has room for. */
    fun shortestVerse(length: (NameVerse) -> Int?): NameVerse? = verses.filter { length(it) != null }.minByOrNull { length(it)!! }

    val tintRgb: Long get() = tint.removePrefix("#").takeIf { it.length == 6 }?.toLongOrNull(16) ?: 0x0D1A15
}

/** A book, as it is cited. */
@Serializable
data class NamesListSource(val title: String, val author: String = "", val publisher: String = "", val edition: String = "", val pages: String = "", val url: String? = null) {
    /** «القواعد المثلى … · محمد بن صالح العثيمين · الجامعة الإسلامية، المدينة المنورة · الطبعة الثالثة، 1421هـ · ص 15-16» */
    val text: String get() = listOf(title, author, publisher, edition, if (pages.isBlank()) "" else "ص $pages").filter { it.isNotBlank() }.joinToString(" · ")
    val page: String? get() = url?.takeIf { it.startsWith("https://") }
}

/** What a name's share card says under the name. */
enum class NameCardText(val id: String, private val arabic: String) {
    AYAH("ayah", "الآية"), TAFSIR("tafsir", "الشرح"), BOTH("both", "الآية والشرح"), MEANING("meaning", "المعنى"), NONE("none", "بدون");

    val title: String get() = tr(arabic)
    fun titleFor(name: NameOfAllah): String = if (this == TAFSIR && name.verses.isEmpty()) tr("الحديث") else title
    val hasAyah: Boolean get() = this == AYAH || this == BOTH
    val hasTafsir: Boolean get() = this == TAFSIR || this == BOTH

    companion object {
        fun of(id: String): NameCardText = entries.firstOrNull { it.id == id } ?: AYAH
        /** A name with no verse has its hadith to show, or only itself until it has one. */
        fun choices(name: NameOfAllah): List<NameCardText> = when {
            name.verses.isNotEmpty() -> entries.filter { it != MEANING || name.explanation != null }
            // D281: a hadith is never shortened, so one too long to read on a card gives way to the explanation.
            else -> listOfNotNull(TAFSIR.takeIf { name.hadith != null && (name.hadithFitsCard || name.explanation == null) }, MEANING.takeIf { name.explanation != null }, NONE)
        }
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
    /** The list's own title, over «الكل». */
    val title: String = "أسماء الله الحسنى",
    /** D281: the book the list itself is from. */
    val listSource: NamesListSource? = null,
) {
    /** D281: al-Muyassar is the King Fahd Complex's. */
    val tafsirCredit: String get() = if (tafsirName == "التفسير الميسر") Tafsir.MOYASSAR_CREDIT else tafsirName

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

        const val MAX_BYTES = 2 * 1024 * 1024

        /** The bundled file, or one from the panel: hidden and empty names are left out, and a bad file is refused whole. */
        fun parse(text: String): NamesOfAllah {
            val file = json.decodeFromString<NamesOfAllah>(text)
            require(file.names.map { it.id }.toSet().size == file.names.size) { "two names with one id" }
            LocalDate.parse(file.firstDay)
            val names = file.names.filter { !it.hidden && it.name.isNotBlank() }.map { name ->
                name.copy(image = name.image?.takeIf(PanelFile::isPath), veil = name.veil.coerceIn(0f, 0.9f),
                    verses = name.verses.filter { it.surah in 1..114 && it.ayah in 1..286 },
                    meaning = name.meaning?.ifBlank { null }, hadith = name.hadith?.ifBlank { null },
                    source = name.source?.ifBlank { null }, url = name.url?.takeIf { it.startsWith("https://") },
                    hadithSource = name.hadithSource?.ifBlank { null }, hadithGrade = name.hadithGrade?.ifBlank { null }, hadithUrl = name.hadithUrl?.takeIf { it.startsWith("https://") })
            }
            require(names.size >= 2) { "no names" }
            // The first name can be hidden on the panel; the turn then starts from the first one shown.
            return file.copy(names = names, firstName = file.firstName.takeIf { first -> names.any { it.id == first } } ?: names.first().id)
        }

        internal fun plain(text: String): String = text.trim().filterNot { it in '\u064B'..'\u0652' }.map {
            when (it) { 'أ', 'إ', 'آ', 'ٱ' -> 'ا'; 'ى', 'ئ' -> 'ي'; 'ؤ' -> 'و'; 'ة' -> 'ه'; else -> it }
        }.joinToString("")
    }
}

/**
 * D267: the panel's row `names_of_allah`, every field optional:
 * `{"file": "names/<…>.json", "visible": true, "home": true, "reminder": {"title","body","time": "HH:MM"}, "words": {"الشرح": "…"}}`.
 * and, for the pages themselves: `"show"` ([Part] ids to `false`), `"font"`, `"name_size"` and `"text_size"` (0.6 to 1.5),
 * `"card": {"texts": ["ayah", …], "first": "tafsir"}`.
 * [file] is a whole list in the shape of the bundled one, in the bucket `panel-files`. [visible] decides for the store's
 * builds in place of the file's own `reviewed`. The words go in with the panel's others (see [AppConfig]).
 */
data class PanelNames(
    val file: String? = null, val visible: Boolean? = null, val onHome: Boolean = true,
    val reminderTitle: String? = null, val reminderBody: String? = null, val reminderTime: LocalTime? = null,
    private val off: Set<String> = emptySet(), val font: String? = null, val nameSize: Float = 1f, val textSize: Float = 1f,
    private val cardTexts: List<NameCardText> = emptyList(), val firstCardText: NameCardText? = null,
) {
    /** The parts of the pages the owner can take away. */
    enum class Part(val id: String) {
        STRIP("strip"), DATE("date"), MEANING("meaning"), VERSE("verse"), TAFSIR("tafsir"), READ("read"), REMINDER("reminder"),
        SHARE("share"), SEARCH("search"), ALL("all"), BRAND("brand"),
    }

    fun shows(part: Part): Boolean = part.id !in off

    /** What the share card of [name] offers: the owner's choices among those the name has, or all of these when none is left. */
    fun cardTexts(name: NameOfAllah): List<NameCardText> = NameCardText.choices(name).let { all -> all.filter { it in cardTexts }.ifEmpty { all } }

    companion object {
        const val KEY = "names_of_allah"

        fun parse(value: JsonElement?): PanelNames {
            val f = value as? JsonObject ?: return PanelNames()
            val reminder = f["reminder"] as? JsonObject ?: JsonObject(emptyMap())
            return PanelNames(
                PanelRead.words(f, "file", 120)?.takeIf(PanelFile::isPath), PanelRead.flag(f, "visible"), PanelRead.flag(f, "home") ?: true,
                PanelRead.words(reminder, "title", 60), PanelRead.words(reminder, "body", 400),
                PanelRead.words(reminder, "time", 5)?.let { runCatching { LocalTime.parse(it) }.getOrNull() },
                off = (f["show"] as? JsonObject)?.let { show -> show.keys.filter { PanelRead.flag(show, it) == false }.toSet() }.orEmpty(),
                font = PanelRead.words(f, "font", 20), nameSize = size(f, "name_size"), textSize = size(f, "text_size"),
                cardTexts = ((f["card"] as? JsonObject)?.get("texts") as? JsonArray).orEmpty().mapNotNull { text -> NameCardText.entries.firstOrNull { it.id == PanelRead.string(text) } },
                firstCardText = (f["card"] as? JsonObject)?.let { PanelRead.text(it, "first") }?.let { id -> NameCardText.entries.firstOrNull { it.id == id } },
            )
        }

        private fun size(f: JsonObject, name: String): Float = (f[name] as? JsonPrimitive)?.takeIf { !it.isString }?.floatOrNull?.takeIf { it in 0.6f..1.5f } ?: 1f

        /** Its words, in the shape of the row `strings`. */
        fun words(value: JsonElement?): Map<String, String> = ((value as? JsonObject)?.get("words") as? JsonObject).orEmpty()
            .mapNotNull { (key, word) -> PanelRead.string(word)?.trim()?.takeIf { AppConfig.acceptsWord(key, it) }?.let { key to it } }.toMap()
    }
}

/** «ذكّرني باسم اليوم»: a daily reminder of the app's own, planned with the panel's ones; the panel may change its words and time. */
object NameReminder {
    const val ID = "c-waqar-name"
    private val eight: LocalTime = LocalTime.of(8, 0)

    /** [chosen]: the minutes of the day the person picked (D276); theirs goes before the panel's. */
    fun time(panel: PanelNames, chosen: String = ""): LocalTime =
        chosen.toIntOrNull()?.takeIf { it in 0 until 1440 }?.let { LocalTime.of(it / 60, it % 60) } ?: panel.reminderTime ?: eight
    fun of(panel: PanelNames, chosen: String = "") = PanelCustomReminder(
        ID, panel.reminderTitle ?: tr("اسم اليوم"), panel.reminderBody ?: tr("تعرّف على اسم اليوم من أسماء الله الحسنى."), time(panel, chosen),
    )
}
