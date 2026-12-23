package com.saudux.waqar.core

import kotlin.math.sqrt
import kotlinx.serialization.Serializable
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

enum class ShareKind(val id: String, private val arabic: String) {
    AYAH("ayah", "آية اليوم"),
    DUA("dua", "دعاء"),
    FRIDAY("friday", "يوم الجمعة"),
    DHIKR("dhikr", "ذكر");

    val title get() = tr(arabic)
}

/** [reference] is the surah and ayah number, for Quran text only. */
data class ShareItem(val id: String, val text: String, val reference: String? = null, val isQuran: Boolean = false)

/**
 * What a share card can say (D96–D101, D112–D115, D133): ayat exactly as the official mushaf prints
 * them, and released Hisn al-Muslim texts without harakat or source. No card has a heading.
 */
object ShareContent {
    const val FRIDAY_NOTE = "اقرأ سورة الكهف، وأكثر من الصلاة على النبي ﷺ."

    internal val duaIds = listOf(
        "WUDU_AFTER_H14", "MOSQUE_ENTRY_H20", "DISTRESS_H123", "DISTRESS_H124", "DISTRESS_H125", "RAIN_H172", "IFTAR_H176", "IFTAR_H177",
    )
    internal val dhikrIds = listOf(
        "WAKE_H1", "WAKE_H3", "AFTER_PRAYER_H69_4", "AFTER_PRAYER_H72", "AFTER_PRAYER_H73", "MORNING_H78", "MORNING_H81", "MORNING_H83",
        "MORNING_H86", "MORNING_H87", "MORNING_H88", "MORNING_H91", "MORNING_H92", "MORNING_H93", "MORNING_H94", "MORNING_H95",
        "MORNING_H96", "MORNING_H98", "EVENING_H97", "SLEEP_H104", "SLEEP_H105", "SLEEP_H108",
    )

    /** Only verses tied to the day: the command to send salawat first, then al-Jumu'ah and al-Kahf. */
    internal val fridayVerses = listOf(
        VerseKey(33, 56), VerseKey(62, 9), VerseKey(62, 10), VerseKey(62, 1), VerseKey(18, 10),
        VerseKey(18, 46), VerseKey(18, 109), VerseKey(18, 1), VerseKey(18, 107),
    )

    fun items(kind: ShareKind, quran: QuranStore, adhkar: AdhkarCatalog): List<ShareItem> {
        // D243: a dhikr as the panel shows it (its words, or hidden), and the owner's own adhkar too.
        val panel = AdhkarPanel.now()
        val byId = adhkar.entries.associateBy { it.id }
        fun hisn(ids: List<String>) = ids.mapNotNull { id ->
            (if (panel == AdhkarPanel.NONE) byId[id] else panel.entry(adhkar, id, verifiedQuran = false))?.let(::spoken)?.let { ShareItem(id, it) }
        }
        fun ayat(keys: List<VerseKey>) = keys.mapNotNull { key ->
            val surah = quran.surah(key.surah) ?: return@mapNotNull null
            quran.verse(key)?.let { ShareItem("${key.surah}:${key.ayah}", QuranStore.displayText(it.uthmani), "${surah.mushafTitle} · ${key.ayah}", true) }
        }
        // D243: the panel's list for this kind, in its order: a verse from the mushaf, or a dhikr.
        // Nothing in it that this phone can show keeps the app's own list.
        ShareTextsPanel.now().of(kind)?.let { list ->
            list.flatMap { item -> PanelReader.verseKey(item)?.let { ayat(listOf(it)) } ?: hisn(listOf(item)) }.ifEmpty { null }?.let { return it }
        }
        return when (kind) {
            ShareKind.AYAH -> ayat(DailyContent.verses)
            ShareKind.DUA -> ayat(DailyContent.ownQuranDuas) + hisn(duaIds)
            ShareKind.FRIDAY -> ayat(fridayVerses)
            ShareKind.DHIKR -> hisn(dhikrIds)
        }
    }

    /**
     * The dhikr on the adhkar page as a card, in the words that page shows. With Quran passages, only
     * the words and the printed verses: no opening line, no source note after them, no reference.
     */
    fun item(entry: AdhkarItem, section: AdhkarSection, quran: QuranStore): ShareItem? {
        val segments = entry.segments ?: return null
        if (segments.all { it.text != null }) {
            if (!entry.mayPublish(verifiedQuran = false)) return null
            val words = segments.map { DhikrPresentation.recitation(it.text!!, entry.id, section) }.filter { it.isNotEmpty() }.joinToString(" ")
            return cleaned(words)?.let { ShareItem(entry.id, it) }
        }
        if (!entry.mayPublish(verifiedQuran = true)) return null
        val lines = segments.take(segments.indexOfLast { it.quran != null } + 1).mapNotNull { segment ->
            val passage = segment.quran ?: return@mapNotNull segment.text?.trim()?.takeIf { text -> text.any(Char::isLetter) }
            // A passage that starts inside a verse is not shared rather than shared wrongly.
            if (passage.fromWord != null) return null
            val verses = (passage.fromAyah..passage.toAyah).map { quran.verse(VerseKey(passage.surah, it)) ?: return null }
            verses.joinToString(" ") { QuranStore.displayText(it.uthmani) }
        }
        return ShareItem(entry.id, lines.joinToString("\n"), isQuran = true)
    }

    /** One step of a staged dhikr, as the page shows it (D134). */
    fun stepItem(id: String, text: String): ShareItem? = cleaned(text)?.let { ShareItem(id, it) }

    private fun spoken(entry: AdhkarItem): String? {
        if (!entry.mayPublish(verifiedQuran = false)) return null
        return cleaned(entry.segments.orEmpty().map { it.text ?: return null }.joinToString(" "))
    }

    /** Keeps what is inside (( )), drops wrapping brackets and stray spaces, and removes harakat. */
    private fun cleaned(raw: String): String? {
        val open = raw.indexOf("((")
        val close = if (open >= 0) raw.indexOf("))", open + 2) else -1
        var text = (if (close >= 0) raw.substring(open + 2, close) else raw).trim()
        if (text.startsWith("(") && text.endsWith(")")) text = text.drop(1).dropLast(1).trim()
        text = text.replace(Regex("\\s+،"), "،").replace(Regex("\\s{2,}"), " ")
        return text.filterNot { it in '\u064B'..'\u0652' || it == '\u0670' }.ifEmpty { null }
    }

    /** Text size as a share of the card's width. Short texts are larger, and so is the small mushaf font. */
    fun textSize(item: ShareItem, base: Double): Double {
        val fit = sqrt(42.0 / item.text.length.coerceAtLeast(1)).coerceIn(0.6, 1.4)
        return base * 1.15 * fit * (if (item.isQuran) 1.45 else 1.0) / 100
    }
}

/** «آخر ما شاركت» (D109): enough to rebuild the card. [text] is set for cards from the adhkar page. */
@Serializable
data class RecentShare(val kind: String, val itemId: String, val templateId: String, val font: String, val text: String? = null)

object RecentShares {
    const val LIMIT = 8
    private val json = Json { ignoreUnknownKeys = true }

    fun parse(text: String?): List<RecentShare> = text?.let { runCatching { json.decodeFromString<List<RecentShare>>(it) }.getOrNull() }.orEmpty()
    fun toJson(list: List<RecentShare>): String = json.encodeToString(list)
    fun adding(share: RecentShare, list: List<RecentShare>): List<RecentShare> = (listOf(share) + (list - share)).take(LIMIT)
}
