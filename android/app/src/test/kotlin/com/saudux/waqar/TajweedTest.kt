package com.saudux.waqar

import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.performClick
import com.saudux.waqar.core.PrintedLayout
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.quran.Leaf
import com.saudux.waqar.ui.quran.MushafInk
import com.saudux.waqar.ui.quran.MushafPages
import com.saudux.waqar.ui.quran.PrintedSource
import com.saudux.waqar.ui.quran.ReaderScreen
import com.saudux.waqar.ui.quran.Tajweed
import com.saudux.waqar.ui.quran.coloured
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** D273: the tajweed colours, hidden until the panel shows their button. */
class TajweedTest : Shots() {
    private val quran get() = app.library.quran!!
    private fun panel(value: String) {
        RemoteConfig.fetch = { _, _ -> """[{"key":"tajweed_button","value":$value}]""".toByteArray() }
        await { RemoteConfig.refresh(app, force = true) }
    }

    @Test fun theButtonIsHiddenUntilThePanelShowsIt() {
        app.prefs.readerTajweed.value = true
        for (value in listOf("false", "\"true\"", "1")) { panel(value); assertFalse(value, Tajweed.isOffered(RemoteConfig.config)) }
        shot("tajweed-hidden") { ReaderScreen(1, null, false) }
        compose.onNodeWithContentDescription("ألوان التجويد").assertDoesNotExist()
        panel("true")
        assertTrue(Tajweed.isOffered(RemoteConfig.config))
    }

    @Test fun theColoursGoOnAndOff() {
        panel("true")
        shot("tajweed-off") { ReaderScreen(1, null, false) }
        val button = compose.onNodeWithContentDescription("ألوان التجويد")
        button.performClick()
        assertTrue(app.prefs.readerTajweed.value)
        compose.waitUntil(20_000) { Thread.sleep(5); Tajweed.words(VerseKey(1, 1)).isNotEmpty() }
        again("tajweed-fatiha")
        button.performClick()
        assertFalse(app.prefs.readerTajweed.value)
    }

    @Test fun pagesInEachLook() {
        panel("true"); Tajweed.load(app); app.prefs.readerTajweed.value = true
        shot("tajweed-baqarah", Look.OLIVE) { ReaderScreen(3, null, false) }
    }

    @Test fun aDarkPage() {
        panel("true"); Tajweed.load(app); app.prefs.readerTajweed.value = true
        shot("tajweed-mulk", Look.CHARCOAL) { ReaderScreen(562, null, false) }
    }

    /** The clip that stands in for single glyphs before Android 12. */
    @Test @org.robolectric.annotation.Config(sdk = [30]) fun anOlderPhone() {
        panel("true"); Tajweed.load(app); app.prefs.readerTajweed.value = true
        shot("tajweed-older") { ReaderScreen(1, null, false) }
    }

    /** D299: with the colours each line holds the print's own words, at the print's size, and stays between the edges. */
    @Test fun theColouredPageKeepsThePrintsLines() {
        val print = app.library.printed!!
        val pages = MushafPages(quran, MushafInk(WaqarFonts.mushafFace()), 390f, 700f, 1f, lines = PrintedSource(print, app.mushafFonts))
        val (width, height) = 390f - 2 * MushafPages.MARGIN to 700f - 2 * MushafPages.BAND
        for (page in 1..604) {
            assertTrue("$page", pages.isPrinted(page))
            val lines = print.page(page)
            val paper = PrintedLayout.sheet(lines, { 0.9f }, width, height).screens.single()
            val screen = pages.sheet(page).screens.single()
            assertEquals("$page", minOf(width / PrintedLayout.WIDEST, height / 15 / PrintedLayout.TALL), pages.sheet(page).size, 0.001f)
            assertEquals("$page", paper.headings, screen.headings)
            assertEquals("$page", paper.basmalas, screen.basmalas)
            val (printed, drawn) = paper.pieces.groupBy { it.middle } to screen.pieces.groupBy { it.middle }
            assertEquals("$page", printed.keys, drawn.keys)
            for ((middle, line) in drawn) {
                assertEquals("$page", printed.getValue(middle).map { it.key }.distinct(), line.map { it.key }.distinct())
                assertTrue("$page", line.first().right <= width + 0.01f && line.last().left >= -0.01f)
                assertTrue("$page", line.zipWithNext().all { (word, next) -> next.right < word.left })
                assertTrue("$page ${line.first().squeeze}", line.all { it.squeeze in 0.75f..1f })
            }
            val text = quran.page(page).joinToString(" ") { it.uthmani }
            assertEquals("$page", text, screen.pieces.joinToString(" ") { it.text })
        }
    }

    /** Every coloured word faces the same letters and glyphs in the app as in the file. */
    @Test fun everyColouredWordIsTheReadersOwn() {
        Tajweed.load(app)
        val ink = MushafInk(WaqarFonts.mushafFace())
        val pages = MushafPages(quran, ink, 390f, 700f, 1f)
        var words = 0
        val wrong = mutableListOf<String>()
        val seen = HashSet<String>()
        for (page in 1..604) {
            val found = HashMap<VerseKey, Int>()
            for (screen in pages.sheet(page).screens) coloured(pages, page, screen) { piece, word ->
                if (word == null) return@coloured
                words++
                found.merge(piece.key, 1, Int::plus)
                assertEquals(piece.text, piece.text.length, word.letters.length)
                if (seen.add(piece.text + word.apart) && ink.glyphCount(piece.text, word.apart) != word.glyphs.length) wrong += "${piece.key} ${piece.text}"
            }
            for (verse in quran.page(page)) assertEquals("${verse.key}", Tajweed.words(verse.key).size, found[verse.key] ?: 0)
        }
        // The whole mushaf, as in the source: a part of it must never ship.
        assertTrue("$words", words > 30_000)
        assertEquals(6140, app.assets.open("Quran/waqar_tajweed.txt").bufferedReader().useLines { it.count() })
        assertEquals("${wrong.take(20)}", 0, wrong.size)
    }
}
