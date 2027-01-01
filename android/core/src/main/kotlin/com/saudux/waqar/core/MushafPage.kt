package com.saudux.waqar.core

import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min

/**
 * The mushaf page that fits the screen without scrolling (owner, 2026-12-19, look «أ»). Whole words only, spread
 * evenly over each block; the lines follow the screen, so they are not the printed page's fifteen. Every length
 * is in dp, and the iPhone's `WaqarMushafPage` does the same sums.
 *
 * [index] counts the words of the page; the end mark belongs to its verse's last word.
 */
class MushafWord(val key: VerseKey, val index: Int, val isVerseStart: Boolean, val text: String, val width: Float, val mark: String?, val markWidth: Float)

/** What the font says, at size 1: the width of a word or of a verse's mark, and of the space between words. */
class MushafFont(val space: Float, val width: (String) -> Float)

/** A word or a verse's end mark in its place. [middle] is the middle of its line; [squeeze] is how much of its width it keeps (D299). */
data class MushafPiece(val key: VerseKey, val text: String, val isMark: Boolean, val isVerseStart: Boolean, val left: Float, val right: Float, val middle: Float, val squeeze: Float = 1f)

data class MushafBox(val left: Float, val top: Float, val right: Float, val bottom: Float)

/** One screenful. [start] is the number its first word has on the page, and [pitch] is from line to line. */
class MushafScreen(val start: Int, val pieces: List<MushafPiece>, val headings: List<Heading>, val basmalas: List<Float>, val pitch: Float) {
    /** [middle] and [height] of the plaque with the surah's name. */
    data class Heading(val surah: Int, val middle: Float, val height: Float)

    val keys: List<VerseKey> = pieces.map { it.key }.distinct()

    /** The first verse that begins here, or the one that fills the whole screen. */
    val firstVerse: VerseKey get() = pieces.firstOrNull { it.isVerseStart }?.key ?: keys.first()

    /** The verse under a finger, or null when it is further than [reach] from any word. */
    fun verseAt(x: Float, y: Float, reach: Float): VerseKey? {
        val line = pieces.filter { abs(it.middle - y) <= pitch / 2 }
        fun away(piece: MushafPiece) = max(0f, max(piece.left - x, x - piece.right))
        return line.minByOrNull(::away)?.takeIf { away(it) <= reach }?.key
    }

    /** One box for each line the verse is on, as high as [height]. */
    fun boxes(key: VerseKey, height: Float): List<MushafBox> = pieces.filter { it.key == key }.groupBy { it.middle }.map { (middle, line) ->
        MushafBox(line.minOf { it.left }, middle - height / 2, line.maxOf { it.right }, middle + height / 2)
    }
}

class MushafSheet(val size: Float, val screens: List<MushafScreen>) {
    /** The screen that has the word at [index]. */
    fun screenAt(index: Int): Int = screens.indexOfLast { it.start <= index }.coerceAtLeast(0)

    companion object {
        /** From one line's middle to the next, in sizes of the text. The font's tallest marks never meet. */
        private const val PITCH = 1.86f
        /** A surah's heading takes a little more than a line. */
        private const val HEADING = 1.22f
        private const val STEP = 0.25f

        private const val RUB = "\u06DE "

        /** The text as stored, cut only at its spaces: «۞» stays with the word it comes before. The last part is the end mark. */
        internal fun parts(verse: Verse): List<String> =
            if (verse.uthmani.startsWith(RUB)) verse.uthmani.drop(RUB.length).split(' ').let { listOf(RUB + it.first()) + it.drop(1) } else verse.uthmani.split(' ')

        /** The number the first word of [key] has on its page. */
        fun startOf(key: VerseKey, page: List<Verse>): Int = page.takeWhile { it.key != key }.sumOf { parts(it).size - 1 }

        private fun words(page: List<Verse>, font: MushafFont): List<MushafWord> = buildList {
            for (verse in page) {
                val parts = parts(verse)
                for (index in 0..parts.size - 2) {
                    val mark = parts.last().takeIf { index == parts.size - 2 }
                    add(MushafWord(verse.key, size, index == 0, parts[index], font.width(parts[index]), mark, mark?.let(font.width) ?: 0f))
                }
            }
        }

        /**
         * The page in a box of [width] by [height]. At [scale] 1 it is as large as one screen allows; a larger scale
         * may need more screens.
         */
        fun of(verses: List<Verse>, font: MushafFont, hasBasmala: (Int) -> Boolean, width: Float, height: Float, scale: Float = 1f): MushafSheet {
            // A surah's first verse starts a new block, under its heading.
            val blocks = words(verses, font).groupBy { it.key.surah }.map { (surah, words) -> surah.takeIf { words.first().key.ayah == 1 } to words }
            val paragraphs = blocks.map { Paragraph(it.second, font.space) }
            fun rows(size: Float) = blocks.flatMapIndexed { index, (heading, _) ->
                buildList {
                    if (heading != null) { add(Row.Heading(heading)); if (hasBasmala(heading)) add(Row.Basmala) }
                    addAll(paragraphs[index].lines(width / size))
                }
            }
            /** The largest size that shows the whole page at once, or [smallest] when none does. */
            fun largest(from: Float, smallest: Float, pitch: Float): Float {
                var size = from
                while (size > smallest && tall(rows(size)) * size * pitch > height) size -= STEP
                return max(size, smallest)
            }
            val top = max(27f, width * 0.07f)
            var pitch = PITCH
            var size = largest(top, 16.5f, pitch)
            if (tall(rows(size)) * size * pitch > height) { pitch *= 0.9f; size = largest(top, 13f, pitch) }
            // However large, the longest word still fits between the edges.
            size = min(size * scale, width / paragraphs.maxOf { it.widest })
            val rows = rows(size)
            val line = size * pitch
            val screens = split(rows, height / line)
            // What is left of the height goes between the lines, up to a fifth more.
            val stretched = line * screens.minOf { height / (tall(it) * line) }.coerceIn(1f, 1.2f)
            return MushafSheet(size, screens.map { place(it, size, stretched, width, height, font.space) })
        }

        private sealed interface Row {
            class Heading(val surah: Int) : Row
            data object Basmala : Row
            class Line(val words: List<MushafWord>, val isLast: Boolean) : Row
        }

        /** In lines. */
        private fun tall(rows: List<Row>): Float = rows.fold(0f) { sum, row -> sum + if (row is Row.Heading) HEADING else 1f }

        /** Screens about as full as each other; a heading never ends one. [room] is in lines. */
        private fun split(rows: List<Row>, room: Float): List<List<Row>> {
            val count = max(1, kotlin.math.ceil(tall(rows) / room - 0.001f).toInt())
            val screens = mutableListOf<List<Row>>()
            var start = 0
            for (left in count downTo 1) {
                if (start == rows.size) break
                val goal = tall(rows.drop(start)) / left
                var filled = 0f
                var end = start
                while (end < rows.size) {
                    val next = tall(rows.subList(end, end + 1))
                    if (end > start && (filled + next > room + 0.01f || left > 1 && filled + next / 2 > goal)) break
                    filled += next; end++
                }
                while (end > start + 1 && end < rows.size && rows[end - 1] !is Row.Line) end--
                screens += rows.subList(start, end)
                start = end
            }
            if (start < rows.size) screens += split(rows.drop(start), room)
            return screens
        }

        private fun place(rows: List<Row>, size: Float, pitch: Float, width: Float, height: Float, space: Float): MushafScreen {
            val pieces = mutableListOf<MushafPiece>()
            val headings = mutableListOf<MushafScreen.Heading>()
            val basmalas = mutableListOf<Float>()
            var y = max(0f, (height - tall(rows) * pitch) / 2)
            for (row in rows) {
                val tall = if (row is Row.Heading) HEADING * pitch else pitch
                val middle = y + tall / 2
                when (row) {
                    is Row.Heading -> headings += MushafScreen.Heading(row.surah, middle, min(tall - 6, size * 2.1f))
                    Row.Basmala -> basmalas += middle
                    is Row.Line -> {
                        val gaps = row.words.size - 1 + row.words.count { it.mark != null }
                        val natural = row.words.sumOf { (it.width + it.markWidth).toDouble() }.toFloat() * size + gaps * space * size
                        val slack = width - natural
                        // A short last line is centred; the others reach both edges.
                        val reaches = gaps > 0 && (slack < 0 || !row.isLast || slack / (gaps * space * size) < 1.5f)
                        val gap = space * size + if (reaches) slack / gaps else 0f
                        var right = if (reaches) width else width - slack / 2
                        fun put(word: MushafWord, text: String, wide: Float, isMark: Boolean) {
                            pieces += MushafPiece(word.key, text, isMark, word.isVerseStart && !isMark, right - wide * size, right, middle)
                            right -= wide * size + gap
                        }
                        for (word in row.words) { put(word, word.text, word.width, false); word.mark?.let { put(word, it, word.markWidth, true) } }
                    }
                }
                y += tall
            }
            val start = rows.firstNotNullOf { (it as? Row.Line)?.words?.first()?.index }
            return MushafScreen(start, pieces, headings, basmalas, pitch)
        }

        /** Breaks a block so that its lines are spread as evenly as they can be, not one by one. */
        private class Paragraph(private val words: List<MushafWord>, private val space: Float) {
            private val wide = FloatArray(words.size) { words[it].width + if (words[it].mark != null) space + words[it].markWidth else 0f }
            val widest = wide.max()

            fun lines(width: Float): List<Row.Line> {
                val count = words.size
                val best = FloatArray(count + 1) { Float.MAX_VALUE }
                val from = IntArray(count + 1)
                best[0] = 0f
                for (end in 1..count) {
                    var natural = -space
                    var gaps = -1
                    for (start in end - 1 downTo 0) {
                        natural += wide[start] + space
                        gaps += if (words[start].mark != null) 2 else 1
                        if (natural > width * 1.02f && start < end - 1) break
                        val ratio = (width - natural) / (max(gaps, 1) * space)
                        val cost = when {
                            ratio < -0.22f && start < end - 1 -> 1e7f
                            end == count && ratio > 1.5f -> 1.5f + 6 * max(0f, 0.6f - natural / width)
                            ratio < 0 -> 16 * ratio * ratio
                            else -> ratio * ratio
                        } + 0.35f
                        if (best[start] + cost < best[end]) { best[end] = best[start] + cost; from[end] = start }
                    }
                }
                val ends = generateSequence(count) { from[it].takeIf { start -> start > 0 } }.toList().asReversed()
                return ends.map { Row.Line(words.subList(from[it], it), isLast = it == count) }
            }
        }
    }
}

/**
 * D253: the reader's two mushafs. «مصحف المدينة» is always one size, so each of the 604 pages is one screen and every
 * screen ends where a verse ends; «مصحف بخط متغيّر» is the reader as it was, with its four sizes. [key] is what is
 * stored, under the iPhone's own names. D261: the Madinah mushaf is drawn from the 1421H print ([PrintedLayout])
 * wherever a page's font is on the phone, and as here otherwise.
 */
enum class ReaderMushaf(val key: String) {
    MADINAH("madinah"), ADJUSTABLE("adjustable");

    /**
     * How large the reader's text is, for `MushafSheet.of`. [chosen] is the size from «حجم الخط» and [phone] is what the
     * phone's own text size adds; neither counts in the Madinah mushaf.
     */
    fun scale(chosen: Float, phone: Float): Float = if (this == MADINAH) 1f else chosen * phone

    companion object {
        fun of(key: String): ReaderMushaf = ReaderMushaf.entries.firstOrNull { it.key == key } ?: MADINAH

        /**
         * D253: the mushaf before any was chosen. It is the Madinah mushaf, except for someone who had already chosen a
         * text size other than the usual one before there were two: they stay in the adjustable mushaf, so nothing
         * changes under them. [storedScale] is the reader's stored text size, null when none is.
         */
        fun first(storedScale: String?): ReaderMushaf = if ((storedScale?.toFloatOrNull() ?: 1f) != 1f) ADJUSTABLE else MADINAH
    }
}
