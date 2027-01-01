package com.saudux.waqar.core

import java.security.MessageDigest
import kotlin.math.max
import kotlin.math.min
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.int
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.long

/**
 * D261: «مصحف المدينة» as the King Fahd Complex printed it in 1421H, in QUL's layout: 604 pages of fifteen lines,
 * each line holding the printed words, drawn with its page's own QPC V2 font, one glyph or a few for each word.
 * The glyphs are that font's own characters, not Arabic text: the verses read aloud stay the Hafs text.
 */
class PrintedWord(val key: VerseKey, val glyphs: String, val isVerseStart: Boolean, val isVerseEnd: Boolean)

class PrintedLine(val number: Int, val kind: Kind, val isCentred: Boolean, val surah: Int, val words: List<PrintedWord>) {
    enum class Kind(val key: String) { AYAH("ayah"), SURAH_NAME("surah_name"), BASMALA("basmallah") }
}

/** The bundled `waqar_madinah_1421.sqlite`; it refuses any file that is not the whole print. */
class PrintedMushaf(private val db: QuranDatabase) {
    init {
        val decision = db.query("SELECT value FROM provenance WHERE key='decision'") { it.text(0) }.singleOrNull()
        if (decision != "D261") throw QuranNotApproved("decision: $decision")
        val counts = db.query("SELECT COUNT(DISTINCT page), (SELECT COUNT(*) FROM word), (SELECT COUNT(*) FROM (SELECT DISTINCT surah, ayah FROM word)) FROM line") { row ->
            List(3, row::int)
        }.single()
        if (counts != listOf(PAGES, WORDS, 6236)) throw QuranNotApproved("counts: $counts")
    }

    /** The page's lines in order, from the top. */
    fun page(number: Int): List<PrintedLine> {
        val words = db.query(
            "SELECT w.id, w.surah, w.ayah, w.word, w.glyph, w.word = (SELECT MAX(x.word) FROM word x WHERE x.surah = w.surah AND x.ayah = w.ayah) " +
                "FROM word w WHERE w.page = $number ORDER BY w.id",
        ) { it.int(0) to PrintedWord(VerseKey(it.int(1), it.int(2)), it.text(4), it.int(3) == 1, it.int(5) == 1) }.toMap()
        return db.query("SELECT line, kind, centered, COALESCE(surah, 0), COALESCE(first_word, 0), COALESCE(last_word, -1) FROM line WHERE page = $number ORDER BY line") { row ->
            val kind = PrintedLine.Kind.entries.first { it.key == row.text(1) }
            PrintedLine(row.int(0), kind, row.int(2) == 1, row.int(3), (row.int(4)..row.int(5)).mapNotNull(words::get))
        }
    }

    companion object {
        const val PAGES = 604
        const val WORDS = 83668
    }
}

/** `waqar_madinah_1421_fonts.json`: the size and SHA-256 of each page's font, which every download must match. */
class PrintFontManifest(private val files: Map<Int, Entry>) {
    data class Entry(val bytes: Long, val sha256: String)

    fun entry(page: Int): Entry? = files[page]
    val totalBytes: Long get() = files.values.sumOf { it.bytes }

    fun matches(page: Int, data: ByteArray): Boolean {
        val entry = files[page] ?: return false
        return data.size.toLong() == entry.bytes && sha256(data) == entry.sha256
    }

    companion object {
        fun fileName(page: Int) = "p$page.ttf"

        /** Null unless it names every one of the 604 pages with a size and a 64-digit SHA-256. */
        fun parse(text: String): PrintFontManifest? = runCatching {
            val root = Json.parseToJsonElement(text).jsonObject
            if (root["pages"]?.jsonPrimitive?.int != PrintedMushaf.PAGES) return null
            val files = root.getValue("files").jsonObject
            val entries = (1..PrintedMushaf.PAGES).associateWith { page ->
                val file = files.getValue(fileName(page)) as JsonObject
                Entry(file.getValue("bytes").jsonPrimitive.long, file.getValue("sha256").jsonPrimitive.content)
            }
            if (files.size != PrintedMushaf.PAGES || entries.values.any { it.bytes <= 0 || !Regex("[0-9a-f]{64}").matches(it.sha256) }) return null
            PrintFontManifest(entries)
        }.getOrNull()

        fun sha256(data: ByteArray): String = MessageDigest.getInstance("SHA-256").digest(data).joinToString("") { "%02x".format(it) }
    }
}

/**
 * The printed page in a box of [width] by [height] dp: fifteen equal line slots from top to bottom, every verse
 * line reaching both edges with the room spread evenly between its words, each glyph drawn on its own. A centred
 * line keeps the words' natural spacing. One size for every page of a screen, from the widest printed line.
 * The answer is a one-screen [MushafSheet], so the reader's taps, rings and highlights work as they do on the Hafs page.
 */
object PrintedLayout {
    const val LINES = 15
    /** The widest printed line of the 604 fonts is 16.15 em of glyph advances (page 254), so this always fits. */
    const val WIDEST = 16.2f
    /** A line slot is never shorter than this many sizes of the glyphs. */
    const val TALL = 1.75f
    /** Between the words of a centred line: the usual room on a justified line of the print, in em. */
    const val GAP = 0.075f

    /** [advance] is a glyph's width at size 1. */
    fun sheet(lines: List<PrintedLine>, advance: (Char) -> Float, width: Float, height: Float): MushafSheet {
        val pitch = height / LINES
        fun natural(word: PrintedWord) = word.glyphs.sumOf { advance(it).toDouble() }.toFloat()
        val ayahs = lines.filter { it.kind == PrintedLine.Kind.AYAH && it.words.isNotEmpty() }
        // A font measured a little wider than the print never pushes a word past the edge.
        val widest = ayahs.maxOfOrNull { line -> line.words.sumOf { natural(it).toDouble() }.toFloat() } ?: 0f
        val size = min(min(width / WIDEST, pitch / TALL), if (widest > 0) width / widest else Float.MAX_VALUE)
        val pieces = mutableListOf<MushafPiece>()
        val headings = mutableListOf<MushafScreen.Heading>()
        val basmalas = mutableListOf<Float>()
        // Pages 1 and 2 have eight lines, in the middle of the page as printed.
        val top = max(0, LINES - lines.size) / 2f * pitch
        lines.forEachIndexed { index, line ->
            val middle = top + (index + 0.5f) * pitch
            when (line.kind) {
                PrintedLine.Kind.SURAH_NAME -> headings += MushafScreen.Heading(line.surah, middle, max(pitch * 0.6f, min(pitch - 6f, size * 2.1f)))
                PrintedLine.Kind.BASMALA -> basmalas += middle
                PrintedLine.Kind.AYAH -> if (line.words.isNotEmpty()) {
                    val widths = line.words.map { natural(it) * size }
                    val gaps = line.words.size - 1
                    val slack = width - widths.sum()
                    val centred = line.isCentred && slack >= gaps * GAP * size || gaps == 0
                    val gap = if (centred) GAP * size else slack / gaps
                    var right = if (centred) width - (slack - gaps * gap) / 2 else width
                    line.words.forEachIndexed { at, word ->
                        // The glyphs of a word touch, right to left; a waqf sign has no width and sits on its word.
                        var x = right
                        word.glyphs.forEachIndexed { glyph, char ->
                            val wide = advance(char) * size
                            pieces += MushafPiece(word.key, char.toString(), word.isVerseEnd, word.isVerseStart && glyph == 0, x - wide, x, middle)
                            x -= wide
                        }
                        right -= widths[at] + gap
                    }
                }
            }
        }
        return MushafSheet(size, listOf(MushafScreen(0, pieces, headings, basmalas, pitch)))
    }

    /**
     * The middle of each word as near as it can be to where the print has it: the line's first and last words keep to its
     * edges, the others move only where two would touch. Least squares with a smallest gap (pool adjacent violators).
     */
    private fun near(line: PrintedLine, advance: (Char) -> Float, widths: List<Float>, width: Float, size: Float): List<Float> {
        val paper = line.words.map { word -> word.glyphs.sumOf { advance(it).toDouble() }.toFloat() * size }
        val gaps = paper.size - 1
        val slack = width - paper.sum()
        val centred = gaps == 0 || line.isCentred && slack >= gaps * GAP * size
        val gap = if (centred) GAP * size else slack / gaps
        var right = if (centred) width - (slack - gaps * gap) / 2 else width
        val goal = paper.map { wide -> (right - wide / 2).also { right -= wide + gap } }.toMutableList()
        if (!centred) { goal[0] = width - widths.first() / 2; goal[gaps] = widths.last() / 2 }
        // In the words' own order, from the right: what each must stay away from the one before it.
        val away = FloatArray(widths.size)
        for (at in 1 until widths.size) away[at] = away[at - 1] + (widths[at - 1] + widths[at]) / 2 + GAP * size
        class Block(var sum: Double, var weight: Double, var count: Int) { val mean get() = sum / weight }
        val blocks = ArrayList<Block>()
        goal.forEachIndexed { at, x ->
            val pull = if (!centred && (at == 0 || at == gaps)) 1e5 else 1.0
            blocks += Block((-x.toDouble() - away[at]) * pull, pull, 1)
            while (blocks.size > 1 && blocks[blocks.size - 2].mean > blocks.last().mean) { val last = blocks.removeAt(blocks.size - 1); blocks.last().apply { sum += last.sum; weight += last.weight; count += last.count } }
        }
        return blocks.flatMap { block -> List(block.count) { block.mean } }.mapIndexed { at, mean -> -(mean + away[at]).toFloat() }
    }

    /**
     * D299: the same page in the Hafs font, for the tajweed colours: the print's own lines with the words of each, at the
     * print's size. With [advance], the page's print font, each word stands where the print has it, or as near as its
     * neighbours let it; without it the words of a line are evenly spaced. A line the Hafs font makes wider than the page
     * is drawn narrower, never smaller. Null when the lines do not hold exactly the page's verses.
     */
    fun hafs(lines: List<PrintedLine>, verses: List<Verse>, font: MushafFont, width: Float, height: Float, advance: ((Char) -> Float)? = null): MushafSheet? {
        val pitch = height / LINES
        val size = min(width / WIDEST, pitch / TALL)
        val lineOf = HashMap<VerseKey, MutableList<Int>>()
        lines.forEachIndexed { index, line -> line.words.forEach { lineOf.getOrPut(it.key) { mutableListOf() } += index } }
        if (lineOf.keys != verses.map { it.key }.toSet()) return null
        class Part(val key: VerseKey, val text: String, val isMark: Boolean, val isStart: Boolean)
        val parts = List(lines.size) { mutableListOf<Part>() }
        for (verse in verses) {
            val cut = MushafSheet.parts(verse)
            val places = lineOf.getValue(verse.key)
            // Two verses (15:7 and 37:130) have a space more or less than the print: counted from their end.
            cut.forEachIndexed { at, text -> parts[places[max(0, at + places.size - cut.size)]] += Part(verse.key, text, at == cut.size - 1, at == 0) }
        }
        val pieces = mutableListOf<MushafPiece>()
        val headings = mutableListOf<MushafScreen.Heading>()
        val basmalas = mutableListOf<Float>()
        val top = max(0, LINES - lines.size) / 2f * pitch
        lines.forEachIndexed { index, line ->
            val middle = top + (index + 0.5f) * pitch
            when (line.kind) {
                PrintedLine.Kind.SURAH_NAME -> headings += MushafScreen.Heading(line.surah, middle, max(pitch * 0.6f, min(pitch - 6f, size * 2.1f)))
                PrintedLine.Kind.BASMALA -> basmalas += middle
                PrintedLine.Kind.AYAH -> {
                    val words = parts[index]
                    val widths = words.map { font.width(it.text) * size }
                    val gaps = words.size - 1
                    val room = width - gaps * GAP * size
                    val squeeze = if (widths.sum() > room) room / widths.sum() else 1f
                    val slack = width - widths.sum() * squeeze
                    val centred = gaps == 0 || line.isCentred && slack >= gaps * font.space * size
                    val gap = if (centred) font.space * size else slack / gaps
                    var right = if (centred) width - (slack - gaps * gap) / 2 else width
                    // The two verses cut differently have no word for word places in the print.
                    val near = advance?.takeIf { words.size == line.words.size }?.let { near(line, it, widths.map { wide -> wide * squeeze }, width, size) }
                    words.forEachIndexed { at, word ->
                        val wide = widths[at] * squeeze
                        if (near != null) right = near[at] + wide / 2
                        pieces += MushafPiece(word.key, word.text, word.isMark, word.isStart, right - wide, right, middle, squeeze)
                        right -= wide + gap
                    }
                }
            }
        }
        return MushafSheet(size, listOf(MushafScreen(0, pieces, headings, basmalas, pitch)))
    }
}
