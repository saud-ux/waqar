package com.saudux.waqar.core

import java.io.File
import java.sql.DriverManager
import kotlin.math.abs
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** D261: the bundled 1421H print, its font manifest, and the page laid out with a made-up font. */
class PrintedMushafTest {
    private val folder = File(System.getProperty("waqar.ios"), "phase-08/WaqarXcodeStarter/App/Resources/Quran")
    private val database = File(folder, "waqar_madinah_1421.sqlite").let {
        JdbcQuran(DriverManager.getConnection("jdbc:sqlite:file:${it.absolutePath.replace('\\', '/')}?mode=ro&immutable=1"))
    }
    private val print = PrintedMushaf(database)
    private val quran = Bundled.quran
    /** Glyph widths that add up to about the print's: a line of ten words is about 15.5 em. */
    private val advance: (Char) -> Float = { glyph -> if (glyph.code % 7 == 0) 0f else 1.2f + (glyph.code % 5) * 0.12f }

    @Test fun everyPageHasItsFifteenLinesAndEveryWordOnce() {
        val seen = mutableListOf<Pair<VerseKey, String>>()
        val allHeadings = mutableListOf<Int>()
        var basmalas = 0
        for (page in 1..PrintedMushaf.PAGES) {
            val lines = print.page(page)
            // The first two pages are printed with eight lines in the middle of the page.
            assertEquals(if (page <= 2) 8 else PrintedLayout.LINES, lines.size, "page $page")
            assertEquals((1..lines.size).toList(), lines.map { it.number }, "page $page")
            for (line in lines) {
                if (line.kind == PrintedLine.Kind.AYAH) assertTrue(line.words.isNotEmpty(), "page $page line ${line.number}")
                else assertTrue(line.words.isEmpty(), "page $page line ${line.number}")
                if (line.kind == PrintedLine.Kind.SURAH_NAME) assertTrue(line.surah in 1..114)
                line.words.forEach { seen += it.key to it.glyphs }
            }
            // The same verses on the same page in both editions.
            val keys = lines.flatMap { l -> l.words.map { it.key } }.distinct()
            assertEquals(quran.page(page).map { it.key }, keys, "page $page")
            // As printed, a surah's name may close the page before the one it begins on (page 76 for an-Nisa').
            val headings = lines.filter { it.kind == PrintedLine.Kind.SURAH_NAME }.map { it.surah }
            val starting = (quran.page(page) + quran.page(minOf(page + 1, PrintedMushaf.PAGES))).filter { it.key.ayah == 1 }.map { it.key.surah }
            assertTrue(starting.containsAll(headings), "page $page")
            allHeadings += headings
            basmalas += lines.count { it.kind == PrintedLine.Kind.BASMALA }
        }
        assertEquals((1..114).toList(), allHeadings)
        assertEquals((1..114).count { it != 1 && it != 9 }, basmalas)
        assertEquals(PrintedMushaf.WORDS, seen.size)
        assertEquals(6236, seen.map { it.first }.distinct().size)
        assertTrue(seen.all { it.second.isNotEmpty() })
    }

    @Test fun eachVerseBeginsOnceAndEndsWithItsMark() {
        val words = (1..PrintedMushaf.PAGES).flatMap { p -> print.page(p).flatMap { it.words } }
        assertEquals(6236, words.count { it.isVerseStart })
        assertEquals(6236, words.count { it.isVerseEnd })
        // The mark is the verse's last word: the next word is another verse's first.
        words.zipWithNext().forEach { (a, b) -> assertEquals(a.isVerseEnd, b.isVerseStart, "${a.key} ${b.key}") }
    }

    @Test fun theFontManifestNamesEveryPage() {
        val manifest = assertNotNull(PrintFontManifest.parse(File(folder, "waqar_madinah_1421_fonts.json").readText()))
        for (page in 1..PrintedMushaf.PAGES) {
            val entry = assertNotNull(manifest.entry(page), "p$page")
            assertTrue(entry.bytes in 100_000..1_000_000, "p$page")
        }
        assertEquals(208, (manifest.totalBytes / 1_000_000).toInt())
        assertNull(PrintFontManifest.parse("{\"pages\":604,\"files\":{}}"))
        assertNull(PrintFontManifest.parse("not json"))
        val data = "abc".toByteArray()
        val one = PrintFontManifest((1..604).associateWith { PrintFontManifest.Entry(3, PrintFontManifest.sha256(data)) })
        assertTrue(one.matches(1, data))
        assertTrue(!one.matches(1, "abd".toByteArray()) && !one.matches(1, "abcd".toByteArray()))
        // With an env var naming a folder of the real fonts, each is checked too (they are not in the repository).
        System.getenv("WAQAR_QPC_FONTS")?.let(::File)?.takeIf { it.isDirectory }?.let { fonts ->
            for (page in 1..PrintedMushaf.PAGES) File(fonts, PrintFontManifest.fileName(page)).takeIf { it.exists() }?.let {
                assertTrue(manifest.matches(page, it.readBytes()), "p$page")
            }
        }
    }

    @Test fun fifteenSlotsAndEveryLineInsideTheWidth() {
        for ((width, height) in listOf(326f to 640f, 286f to 430f, 760f to 300f)) for (page in 1..PrintedMushaf.PAGES) {
            val lines = print.page(page)
            val sheet = PrintedLayout.sheet(lines, advance, width, height)
            val where = "page $page in $width x $height"
            val screen = sheet.screens.single()
            assertEquals(0, screen.start)
            assertEquals(height / PrintedLayout.LINES, screen.pitch, 0.001f)
            assertTrue(sheet.size <= width / PrintedLayout.WIDEST + 0.001f && sheet.size <= screen.pitch / PrintedLayout.TALL + 0.001f, where)
            // Every line in the middle of its own slot.
            val middles = (screen.pieces.map { it.middle } + screen.headings.map { it.middle } + screen.basmalas).distinct().sorted()
            assertEquals(lines.size, middles.size, where)
            middles.zipWithNext().forEach { (a, b) -> assertEquals(screen.pitch, b - a, 0.01f, where) }
            assertTrue(middles.first() - screen.pitch / 2 > -0.01f && middles.last() + screen.pitch / 2 < height + 0.01f, where)
            assertTrue(screen.headings.all { it.height <= screen.pitch }, where)
            val glyphs = lines.flatMap { l -> l.words.flatMap { w -> w.glyphs.map { it.toString() } } }
            assertEquals(glyphs, screen.pieces.map { it.text }, where)
            val ayahs = lines.filter { it.kind == PrintedLine.Kind.AYAH }
            for ((line, pieces) in ayahs.zip(screen.pieces.groupBy { it.middle }.values)) {
                assertTrue(pieces.all { it.left > -0.01f && it.right < width + 0.01f }, where)
                // Right to left, never overlapping.
                pieces.zipWithNext().forEach { (a, b) -> assertTrue(b.right <= a.left + 0.001f, "$where: glyphs overlap") }
                if (!line.isCentred) {
                    assertEquals(width, pieces.first().right, 0.01f, where)
                    assertEquals(0f, pieces.last().left, 0.05f, where)
                } else assertEquals(width - pieces.first().right, pieces.last().left, 0.05f, where)
            }
        }
    }

    @Test fun aTapFindsTheVerseUnderIt() {
        val sheet = PrintedLayout.sheet(print.page(50), advance, 326f, 640f)
        val screen = sheet.screens.single()
        for (piece in screen.pieces.filter { it.right - it.left > 1f }) {
            assertEquals(piece.key, screen.verseAt((piece.left + piece.right) / 2, piece.middle, reach = 10f))
        }
        assertNull(screen.verseAt(160f, -100f, reach = 10f))
        for (key in screen.keys) assertTrue(screen.boxes(key, screen.pitch).all { abs(it.bottom - it.top - screen.pitch) < 0.01f })
    }

    /** D299: with the page's font each word of the Hafs page is nearer to its printed place, and none touches the next. */
    @Test fun theColouredPageKeepsTheWordsPlaces() {
        val font = MushafFont(0.22f) { text -> 0.5f + text.count { it in '\u0621'..'\u064A' } * 0.24f }
        var (even, near) = 0.0 to 0.0
        for (page in listOf(1, 2, 3, 42, 172, 262, 451, 565, 604)) {
            val lines = print.page(page)
            val verses = quran.page(page)
            val paper = PrintedLayout.sheet(lines, advance, 356f, 632f).screens.single().pieces.groupBy { it.middle }
            val sheets = listOf(null, advance).map { PrintedLayout.hafs(lines, verses, font, 356f, 632f, it)!!.screens.single().pieces.groupBy { piece -> piece.middle } }
            for (line in lines.filter { it.words.isNotEmpty() }) {
                val middle = sheets[0].keys.sorted()[lines.filter { it.words.isNotEmpty() }.indexOf(line)]
                val (plain, close) = sheets.map { it.getValue(middle) }
                assertEquals(plain.map { it.text }, close.map { it.text })
                assertTrue(close.zipWithNext().all { (word, next) -> next.right < word.left }, "page $page")
                assertTrue(close.first().right <= 356.01f && close.last().left >= -0.01f, "page $page")
                if (line.words.size != plain.size) continue
                var at = 0
                line.words.forEachIndexed { index, word ->
                    val glyphs = paper.getValue(middle).subList(at, at + word.glyphs.length)
                    at += word.glyphs.length
                    val goal = (glyphs.first().right + glyphs.last().left) / 2
                    even += abs((plain[index].left + plain[index].right) / 2 - goal)
                    near += abs((close[index].left + close[index].right) / 2 - goal)
                }
            }
        }
        assertTrue(near < even * 0.75, "$near of $even")
    }
}
