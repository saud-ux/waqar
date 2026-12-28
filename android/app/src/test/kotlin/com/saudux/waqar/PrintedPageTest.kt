package com.saudux.waqar

import com.saudux.waqar.core.PrintFontManifest
import com.saudux.waqar.core.ReaderMushaf
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.quran.MushafInk
import com.saudux.waqar.ui.quran.MushafPages
import com.saudux.waqar.ui.quran.PrintedSource
import com.saudux.waqar.ui.quran.ReaderScreen
import java.io.File
import java.io.IOException
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test

/**
 * D261: «مصحف المدينة» with and without its page fonts. The fonts are not in the repository, so the print itself is
 * drawn only when `WAQAR_QPC_FONTS` names a folder holding `p1.ttf` … `p604.ttf`; without them every page must be the
 * Hafs page exactly as before.
 */
class PrintedPageTest : Shots() {
    private val quran get() = app.library.quran!!
    private val fonts get() = app.mushafFonts
    private val source get() = PrintedSource(app.library.printed!!, fonts)
    private fun pages(print: PrintedSource?) = MushafPages(quran, MushafInk(WaqarFonts.mushafFace()), 390f, 700f, 1f, print)
    private val folder: File? get() = System.getenv("WAQAR_QPC_FONTS")?.let(::File)?.takeIf { File(it, "p403.ttf").exists() }

    @Test fun theBundledPrintAndManifestOpen() {
        assertNotNull(app.library.printed)
        assertEquals(604, (1..604).count { app.library.printFonts!!.entry(it) != null })
        assertFalse("unit tests never download", fonts.allowsNetwork)
    }

    @Test fun aPageWithoutItsFontIsTheHafsPage() {
        await { fonts.deleteAll().join() }
        val printed = pages(source)
        val hafs = pages(null)
        for (page in listOf(1, 2, 42, 76, 187, 403, 604)) {
            assertNull("page $page", printed.printInk(page))
            assertEquals("page $page", hafs.sheet(page).screens.flatMap { it.pieces }.map { it.text }, printed.sheet(page).screens.flatMap { it.pieces }.map { it.text })
            assertEquals("page $page", hafs.sheet(page).size, printed.sheet(page).size, 0.0001f)
        }
        // Asking for a page offline changes nothing and says nothing alarming.
        fonts.want(403)
        assertFalse(fonts.has(403))
        assertTrue(fonts.loading.isEmpty())
        app.prefs.readerMushaf.value = ReaderMushaf.MADINAH.key
        shot("reader-print-missing") { ReaderScreen(403, null, isTabHome = false) }
    }

    @Test fun aFontThatDoesNotMatchIsRefused() {
        val refused = try { await { fonts.keep(403, ByteArray(1000)) }; false } catch (_: IOException) { true }
        assertTrue(refused)
        assertFalse(fonts.has(403))
        assertNull(pages(source).printInk(403))
    }

    @Test fun aPageWithItsFontIsThePrintsFifteenLines() {
        val folder = folder
        assumeTrue("no WAQAR_QPC_FONTS", folder != null)
        for (page in listOf(1, 2, 76, 77, 403, 604)) await { fonts.keep(page, File(folder!!, PrintFontManifest.fileName(page)).readBytes()) }
        val pages = pages(source)
        for (page in listOf(1, 2, 76, 77, 403, 604)) {
            assertNotNull("page $page", pages.printInk(page))
            val screen = pages.sheet(page).screens.single()
            val lines = app.library.printed!!.page(page)
            assertEquals(lines.sumOf { l -> l.words.sumOf { it.glyphs.length } }, screen.pieces.size)
            val inside = 390f - 2 * MushafPages.MARGIN
            assertTrue(screen.pieces.all { it.left > -0.5f && it.right < inside + 0.5f })
        }
        app.prefs.readerMushaf.value = ReaderMushaf.MADINAH.key
        shot("reader-print-403") { ReaderScreen(403, VerseKey(29, 56), isTabHome = false) }
        await { fonts.deleteAll().join() }
        assertFalse(fonts.has(403))
    }
}
