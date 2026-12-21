package com.saudux.waqar.core

import java.text.Normalizer

data class VerseKey(val surah: Int, val ayah: Int)

/**
 * [uthmani] is the Complex's own text: shown exactly as stored, never edited or normalized.
 * [imlaei] is its everyday spelling, for screen readers only.
 */
data class Verse(val key: VerseKey, val page: Int, val juz: Int, val uthmani: String, val imlaei: String)

data class SurahInfo(val number: Int, val name: String, val firstPage: Int, val ayahCount: Int) {
    /** As the mushaf writes it, in every language: for the mushaf itself, copied verses and share cards. */
    val mushafTitle get() = "سُورَةُ $name"
    /** «الملك», or «Al-Mulk» in another language. */
    val shownName get() = Words.surah(number) ?: name
    val title get() = if (Words.isArabic) mushafTitle else tr("سورة {}", shownName)
}

data class JuzStart(val juz: Int, val page: Int, val key: VerseKey)

interface QuranRow {
    fun int(column: Int): Int
    fun text(column: Int): String
}

/** Read-only access to the bundled SQLite file; Android and the tests each bring their own driver. */
interface QuranDatabase {
    fun <T> query(sql: String, argument: String? = null, read: (QuranRow) -> T): List<T>
}

class QuranNotApproved(reason: String) : Exception(reason)

/** Refuses any database that is not the verified import with the full 6236 / 114 / 604 / 30 counts. */
class QuranStore(private val db: QuranDatabase) {
    val surahs: List<SurahInfo>
    val juzStarts: List<JuzStart>

    /** The Basmala as published in verse 1:1, without that verse's end mark. */
    val basmala: String

    init {
        val state = db.query("SELECT value FROM provenance WHERE key='state'") { it.text(0) }.singleOrNull()
        if (state != "VERIFIED_IMPORT_RIGHTS_REVIEWED") throw QuranNotApproved("state: $state")
        val counts = db.query("SELECT COUNT(*),COUNT(DISTINCT sura),COUNT(DISTINCT page),COUNT(DISTINCT juz) FROM verse") { row ->
            List(4, row::int)
        }.single()
        if (counts != listOf(6236, 114, 604, 30)) throw QuranNotApproved("counts: $counts")
        surahs = db.query("SELECT sura, MIN(sura_name_ar), MIN(page), COUNT(*) FROM verse GROUP BY sura ORDER BY sura") {
            SurahInfo(it.int(0), it.text(1), it.int(2), it.int(3))
        }
        juzStarts = db.query(
            "SELECT v.juz, v.page, v.sura, v.aya FROM verse v JOIN (SELECT juz, MIN(sura * 1000 + aya) AS k FROM verse GROUP BY juz) f " +
                "ON v.juz = f.juz AND v.sura * 1000 + v.aya = f.k ORDER BY v.juz",
        ) { JuzStart(it.int(0), it.int(1), VerseKey(it.int(2), it.int(3))) }
        basmala = verse(VerseKey(1, 1))!!.uthmani.substringBefore(END_OF_AYAH).trim()
    }

    fun verse(key: VerseKey): Verse? = verses("sura=${key.surah} AND aya=${key.ayah}").firstOrNull()
    fun page(number: Int): List<Verse> = verses("page=$number")
    fun surahVerses(number: Int): List<Verse> = verses("sura=$number")
    fun surah(number: Int): SurahInfo? = surahs.getOrNull(number - 1)
    fun juzForPage(page: Int): Int = juzStarts.lastOrNull { it.page <= page }?.juz ?: 1

    /** Al-Fatihah has it as its first verse, and at-Tawbah has none. */
    fun showsBasmalaBefore(surah: Int): Boolean = surah != 1 && surah != 9

    /** Matches the separate normalized index; the verses returned keep their official text. */
    fun search(text: String, limit: Int = 50): List<Verse> {
        val query = normalized(text).ifEmpty { return emptyList() }
        val pattern = "%" + query.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%"
        return verses("normalized_search LIKE ? ESCAPE '\\'", pattern, limit.coerceIn(1, 100))
    }

    private fun verses(where: String, argument: String? = null, limit: Int = 300): List<Verse> =
        db.query("SELECT sura,aya,page,juz,uthmani,imlaei FROM verse WHERE $where ORDER BY sura,aya LIMIT $limit", argument) {
            Verse(VerseKey(it.int(0), it.int(1)), it.int(2), it.int(3), it.text(4), it.text(5))
        }

    companion object {
        private const val END_OF_AYAH = '\u06DD'

        /**
         * Keeps the end-of-ayah mark on the last word's line with an invisible WORD JOINER before it.
         * Every official character stays, in order.
         */
        fun displayText(uthmani: String): String {
            val mark = uthmani.lastIndexOf(END_OF_AYAH)
            if (mark < 1 || uthmani[mark - 1] != ' ') return uthmani
            return uthmani.substring(0, mark) + '\u2060' + uthmani.substring(mark)
        }

        /** For search input only. */
        fun normalized(text: String): String = buildString {
            for (c in Normalizer.normalize(text, Normalizer.Form.NFKD)) when {
                Character.getType(c).toByte() in marks || c == '\u0640' || c in '\u06D6'..'\u06ED' -> Unit
                c == '\u200E' || c == '\u200F' || c == '\u061C' -> Unit
                c == 'ٱ' -> append('ا')
                c == 'ى' -> append('ي')
                else -> append(c)
            }
        }.split(Regex("\\s+")).filter { it.isNotEmpty() }.joinToString(" ")

        private val marks = setOf(Character.NON_SPACING_MARK, Character.COMBINING_SPACING_MARK, Character.ENCLOSING_MARK)
    }
}
