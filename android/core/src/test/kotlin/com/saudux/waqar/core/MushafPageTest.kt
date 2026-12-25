package com.saudux.waqar.core

import kotlin.math.abs
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** The whole mushaf laid out with a made-up font: what is on the screens, not how it looks. */
class MushafPageTest {
    private val quran = Bundled.quran
    private val font = MushafFont(0.22f) { text -> text.count(Char::isLetter) * 0.42f + 0.3f }
    private fun sheet(page: Int, width: Float = 356f, height: Float = 640f, scale: Float = 1f) =
        MushafSheet.of(quran.page(page), font, quran::showsBasmalaBefore, width, height, scale)

    @Test fun everyPageIsCompleteInsideItsScreens() {
        for ((width, height, scale) in listOf(Triple(356f, 640f, 1f), Triple(286f, 430f, 1f), Triple(356f, 640f, 1.3f), Triple(800f, 230f, 1f), Triple(760f, 980f, 1.7f))) for (page in 1..604) {
            val sheet = sheet(page, width, height, scale)
            val where = "page $page in $width x $height at $scale"
            val expected = quran.page(page).joinToString(" ") { it.uthmani }
            assertEquals(expected, sheet.screens.flatMap { it.pieces }.joinToString(" ") { it.text }, where)
            val headings = quran.page(page).filter { it.key.ayah == 1 }.map { it.key.surah }
            assertEquals(headings, sheet.screens.flatMap { s -> s.headings.map { it.surah } }, where)
            assertEquals(headings.count(quran::showsBasmalaBefore), sheet.screens.sumOf { it.basmalas.size }, where)
            for (screen in sheet.screens) {
                val middles = screen.pieces.map { it.middle }.distinct()
                assertTrue(middles.first() - screen.pitch / 2 > -1f && middles.last() + screen.pitch / 2 < height + 1f, where)
                assertTrue(screen.headings.all { it.middle - it.height / 2 > -1f && it.middle < middles.last() }, where)
                assertTrue(middles.zipWithNext().all { (a, b) -> b - a > screen.pitch - 0.1f }, where)
                for (line in screen.pieces.groupBy { it.middle }.values) {
                    assertTrue(line.first().right < width + 0.1f && line.last().left > -0.1f, where)
                    assertTrue(line.zipWithNext().all { (a, b) -> b.right < a.left }, "$where: words overlap")
                    assertTrue(!line.first().isMark, "$where: a mark begins a line")
                }
            }
        }
    }

    @Test fun aPhoneShowsThePageAtOnceAndLargerTextTakesMoreScreens() {
        val screens = (1..604).map { sheet(it).screens.size }
        assertTrue(screens.all { it == 1 }, "pages with more: ${screens.withIndex().filter { it.value > 1 }.map { it.index + 1 }}")
        assertTrue(sheet(42, scale = 1.3f).screens.size > 1)
        assertTrue(sheet(42, scale = 1.3f).size > sheet(42).size)
    }

    /** D253. */
    @Test fun theMadinahMushafHasOneSizeAndTheAdjustableOneKeepsItsSizes() {
        for (chosen in listOf(0.88f, 1f, 1.15f, 1.3f)) for (phone in listOf(1f, 1.5f, 2f)) {
            assertEquals(1f, ReaderMushaf.MADINAH.scale(chosen, phone))
            assertEquals(chosen * phone, ReaderMushaf.ADJUSTABLE.scale(chosen, phone))
        }
        val screens = (1..604).map { sheet(it, scale = ReaderMushaf.MADINAH.scale(1.3f, 2f)).screens.size }
        assertTrue(screens.all { it == 1 }, "pages with more: ${screens.withIndex().filter { it.value > 1 }.map { it.index + 1 }}")
        assertTrue(sheet(42, scale = ReaderMushaf.ADJUSTABLE.scale(1.3f, 1f)).screens.size > 1)
    }

    @Test fun theFirstMushafIsMadinahUnlessASizeWasAlreadyChosen() {
        for (stored in listOf(null, "", "1", "1.0", "damaged")) assertEquals(ReaderMushaf.MADINAH, ReaderMushaf.first(stored), "$stored")
        for (stored in listOf("0.88", "1.15", "1.3")) assertEquals(ReaderMushaf.ADJUSTABLE, ReaderMushaf.first(stored), stored)
        assertEquals(ReaderMushaf.MADINAH, ReaderMushaf.of("madinah")); assertEquals(ReaderMushaf.ADJUSTABLE, ReaderMushaf.of("adjustable"))
        assertEquals(ReaderMushaf.MADINAH, ReaderMushaf.of("")); assertEquals(listOf("madinah", "adjustable"), ReaderMushaf.entries.map { it.key })
    }

    @Test fun aPlaceIsFoundAgainAtAnotherSize() {
        for (page in listOf(1, 42, 50, 187, 576, 604)) {
            val verses = quran.page(page)
            for (scale in listOf(1f, 1.3f, 1.7f)) {
                val sheet = sheet(page, scale = scale)
                for (verse in verses) {
                    val screen = sheet.screens[sheet.screenAt(MushafSheet.startOf(verse.key, verses))]
                    assertTrue(screen.pieces.any { it.key == verse.key && it.isVerseStart }, "${verse.key} on page $page at $scale")
                }
                sheet.screens.forEachIndexed { index, screen -> assertEquals(index, sheet.screenAt(screen.start)) }
                assertEquals(sheet.screens.lastIndex, sheet.screenAt(Int.MAX_VALUE))
                assertEquals(verses.first().key, sheet.screens.first().firstVerse)
            }
        }
    }

    @Test fun theVerseUnderAFinger() {
        val screen = sheet(42).screens.single()
        for (piece in screen.pieces) assertEquals(piece.key, screen.verseAt((piece.left + piece.right) / 2, piece.middle, 0f))
        assertNull(screen.verseAt(-40f, screen.pieces.first().middle, 10f))
        assertNull(screen.verseAt(100f, -60f, 10f))
        val key = VerseKey(2, 255)
        val boxes = screen.boxes(key, 20f)
        assertEquals(screen.pieces.filter { it.key == key }.map { it.middle }.distinct().size, boxes.size)
        assertTrue(boxes.all { abs(it.bottom - it.top - 20f) < 0.01f && it.left < it.right })
    }
}
