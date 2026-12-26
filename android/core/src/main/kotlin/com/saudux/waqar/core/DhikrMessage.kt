package com.saudux.waqar.core

import java.net.URI
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/**
 * The link of one dhikr (D230): `https://waqarapp.com/d/<id>`. With WAQAR on the phone it opens that dhikr
 * and its counter; without it, the web page of design 57 «أوضح» shows the dhikr with a counter.
 */
object DhikrLinks {
    const val HOST = "waqarapp.com"
    private val id = Regex("[A-Z][A-Z0-9_]{0,47}")

    fun url(id: String) = "https://$HOST/d/$id"

    /** The dhikr id in a WAQAR web link; null for any other address. Only the id's shape is checked here. */
    fun parse(link: String): String? {
        if (link.length > 256) return null
        val uri = runCatching { URI(link) }.getOrNull() ?: return null
        if (uri.scheme?.lowercase() != "https" || uri.rawUserInfo != null || uri.port !in listOf(-1, 443)) return null
        if (uri.host?.lowercase() !in listOf(HOST, "www.$HOST")) return null
        val parts = uri.path.orEmpty().split('/').filter { it.isNotEmpty() }
        return parts.takeIf { it.size == 2 && it[0] == "d" && id.matches(it[1]) }?.get(1)
    }
}

/** A piece of the words: the source's own text, or verses exactly as the mushaf prints them. */
data class MessageWords(val text: String, val isQuran: Boolean = false)

/**
 * «ماذا يكون في الرسالة», «سطر منك» and «زخرفة» (design 52, way 3). Kept as one JSON value under the same key
 * on both phones, so the last choices come back.
 */
@Serializable
data class MessageChoices(
    val tashkeel: Boolean = true,
    val count: Boolean = true,
    val section: Boolean = true,
    val source: Boolean = false,
    val link: Boolean = true,
    val note: String = "",
    val decoration: String = "",
    /** The note was written by the user, not one of the ready lines. */
    val ownNote: Boolean = false,
) {
    fun toJson(): String = json.encodeToString(serializer(), this)

    companion object {
        const val KEY = "waqar.dhikr.message.v1"
        private val json = Json { ignoreUnknownKeys = true; encodeDefaults = true }
        fun parse(text: String?): MessageChoices =
            text?.let { runCatching { json.decodeFromString(serializer(), it) }.getOrNull() } ?: MessageChoices()
    }
}

/** The message as the friend gets it. A null part is left out; [text] is what is sent. */
data class DhikrMessageText(
    val note: String?,
    val words: String,
    /** «3 مرات · أذكار الصباح» */
    val details: String?,
    /** «من حصن المسلم» */
    val source: String?,
    /** The dhikr's own link; null when the user turned «الرابط والعدّاد» off. */
    val link: String?,
) {
    val linkLine get() = tr("افتح الذكر وعدّاده:")
    val text: String get() = listOfNotNull(note, words, details, source, link?.let { "$linkLine\n$it" }).joinToString("\n\n")
}

/**
 * The dhikr shared as words (design 51 «ب», design 52 way 3). The words are the ones the adhkar page shows:
 * the source's own text through [DhikrPresentation.recitation], and Quran passages from the official mushaf.
 * Taking the harakat off touches only the source's text, never a verse.
 */
object DhikrMessage {
    const val NOTE_LIMIT = 60
    val decorations = listOf("✦", "🌿", "🤍")
    /** The three ready lines of «سطر منك». */
    val notes get() = listOf(tr("لا تنساني من دعائك"), tr("تذكير لي ولك"), tr("أجر لي ولك بإذن الله"))

    fun times(count: Int): String = when (count) {
        1 -> tr("مرة واحدة")
        2 -> tr("مرتين")
        in 3..10 -> tr("{} مرات", count)
        else -> tr("{} مرة", count)
    }

    /** Harakat, tanween, shadda, sukun and the small alif off; the letters stay as they are. */
    fun bare(text: String): String = text.filterNot { it in '\u064B'..'\u065F' || it == '\u0670' }

    /** One line, at most [NOTE_LIMIT] letters. */
    fun cleanNote(text: String): String = text.replace(Regex("\\s+"), " ").trim().take(NOTE_LIMIT).trim()

    /** «من حصن المسلم» and the other approved books; null for a source with no short name. */
    fun sourceLine(entry: AdhkarItem): String? = entry.source.work.let { work ->
        when {
            // D243: the owner's line, as written.
            entry.panelSource != null -> entry.panelSource
            work.startsWith("حصن المسلم") -> tr("من حصن المسلم")
            work.startsWith("القرآن الكريم") -> tr("من القرآن الكريم")
            work.startsWith("رياض الصالحين") -> tr("من رياض الصالحين")
            // D255: the two official Saudi pages.
            work.startsWith("بوابة القاصد") -> tr("من بوابة القاصد")
            work.startsWith("نسك") -> tr("من منصة نسك")
            else -> null
        }
    }

    /**
     * The words of [entry] as its page shows them; null when it may not be shown, or when it has verses and
     * the mushaf is not available. [step] replaces them for a staged dhikr (D134).
     */
    fun words(entry: AdhkarItem, section: AdhkarSection, quran: QuranStore?, step: String? = null): List<MessageWords>? {
        if (!entry.mayPublish(verifiedQuran = quran != null)) return null
        if (step != null) return listOf(MessageWords(step))
        fun said(raw: String) = DhikrPresentation.recitation(raw, entry.id, section).takeIf { it.isNotEmpty() }?.let(::MessageWords)
        fun verses(ref: QuranPassage) = quran?.let { passage(ref, it) }?.let { MessageWords(it, isQuran = true) }
        val segments = entry.segments.orEmpty()
        val parts = when {
            // The source's words here describe the method; the page shows the surahs, each after the basmala.
            entry.id == "SLEEP_H99" -> segments.mapNotNull { it.quran }.flatMap { listOf(MessageWords("بسم الله الرحمن الرحيم"), verses(it) ?: return null) }
            else -> segments.flatMap { segment ->
                listOfNotNull(segment.text?.let(::said), segment.quran?.let { verses(it) ?: return null })
            } + listOfNotNull(entry.bodyAr?.let(::said), entry.quranRef?.let { verses(it) ?: return null })
        }
        return parts.ifEmpty { null }
    }

    /** As the page shows a passage: one paragraph, dropping the words before [QuranPassage.fromWord] (D193). */
    fun passage(ref: QuranPassage, quran: QuranStore): String? {
        val verses = (ref.fromAyah..ref.toAyah).map { quran.verse(VerseKey(ref.surah, it)) ?: return null }
        return verses.mapIndexed { index, verse ->
            val shown = QuranStore.displayText(verse.uthmani)
            val from = ref.fromWord
            if (index > 0 || from == null || from <= 1) shown
            else shown.split(" ").let { if (it.first() == "\u06DE") it.drop(1) else it }.drop(from - 1).joinToString(" ")
        }.joinToString(" ")
    }

    fun compose(
        id: String, words: List<MessageWords>, choices: MessageChoices, count: Int, sectionTitle: String, source: String?,
    ): DhikrMessageText {
        val said = words.joinToString("\n") { if (choices.tashkeel || it.isQuran) it.text else bare(it.text) }
        val decoration = choices.decoration.trim().takeIf { it in decorations }
        val details = listOfNotNull(times(count).takeIf { choices.count }, sectionTitle.takeIf { choices.section }).joinToString(" · ")
        return DhikrMessageText(
            note = cleanNote(choices.note).ifEmpty { null },
            words = decoration?.let { "$it $said $it" } ?: said,
            details = details.ifEmpty { null },
            source = source.takeIf { choices.source },
            link = DhikrLinks.url(id).takeIf { choices.link },
        )
    }

    /** Beside the card picture: the link only, so the friend can open the dhikr and its counter. */
    fun cardText(id: String): String = "${tr("افتح الذكر وعدّاده:")}\n${DhikrLinks.url(id)}"
}
