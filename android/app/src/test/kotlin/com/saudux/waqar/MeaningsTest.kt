package com.saudux.waqar

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isRoot
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTouchInput
import com.saudux.waqar.core.Language
import com.saudux.waqar.core.QuranMeanings
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.Words
import com.saudux.waqar.ui.more.Source
import com.saudux.waqar.ui.more.SourceDetailScreen
import com.saudux.waqar.ui.quran.QuranSearchScreen
import com.saudux.waqar.ui.quran.ReaderScreen
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/** D234: the Quran's meanings in English from QuranEnc (Rowwad Translation Center), shown with the verse and credited. */
class MeaningsTest : Shots() {
    private val arabic = Regex("[\\u0621-\\u064A]")
    private val meanings: QuranMeanings get() = app.library.meanings(Language.ENGLISH)!!
    private val quran get() = app.library.quran!!

    @After fun backToArabic() = Words.use(Language.ARABIC)

    @Test fun theFileIsRowwadFromQuranEncWithItsVersion() {
        assertEquals("en", meanings.language)
        assertEquals("1.0.22", meanings.version)
        assertEquals("Rowwad Translation Center", meanings.publisher)
        assertEquals("QuranEnc.com", meanings.source)
        assertEquals(1796818402L, meanings.lastUpdate)
        assertEquals("English Translation - Rowwad Translation Center · v1.0.22 · Source: QuranEnc.com", meanings.credit)
        assertNull("Arabic has the Quran itself", app.library.meanings(Language.ARABIC))
    }

    @Test fun aFewVersesWordForWord() {
        assertEquals("In the name of Allah, the Most Compassionate, the Most Merciful.", meanings.meaning(VerseKey(1, 1))!!.text)
        assertEquals("", meanings.meaning(VerseKey(1, 1))!!.notes)
        val throne = meanings.meaning(VerseKey(2, 255))!!
        assertTrue(throne.text, throne.text.startsWith("Allah: none has the right to be worshiped except Him, the Ever-Living[1]"))
        assertEquals("from among jinn and mankind[1].”", meanings.meaning(VerseKey(114, 6))!!.text)
        assertTrue(throne.notes.endsWith("It is the greatest verse in the Qur’an."))
        // The footnotes come with the verse they belong to.
        val praise = meanings.meaning(VerseKey(1, 2))!!
        assertEquals("All praise is due to Allah[1], the Lord[2] of the worlds[3],", praise.text)
        assertTrue(praise.notes.startsWith("[1] Allah is God’s unique name"))
        assertNull(meanings.meaning(VerseKey(1, 8))); assertNull(meanings.meaning(VerseKey(115, 1)))
    }

    @Test fun everyVerseOfTheMushafHasItsMeaning() {
        assertEquals(6236, meanings.count)
        val missing = quran.surahs.flatMap { surah -> (1..surah.ayahCount).map { VerseKey(surah.number, it) } }
            .filter { meanings.meaning(it)?.text.isNullOrBlank() }
        assertEquals(emptyList<VerseKey>(), missing)
        for (surah in quran.surahs) assertNull("surah ${surah.number} has more", meanings.meaning(VerseKey(surah.number, surah.ayahCount + 1)))
        // A translation, not the Quran: no Arabic letters stand in for it.
        assertTrue(quran.surahs.all { s -> (1..s.ayahCount).none { arabic in meanings.meaning(VerseKey(s.number, it))!!.text } })
    }

    @Test fun onlyInEnglishAndFromTheLanguageOnScreen() {
        assertNull(app.library.meaning(VerseKey(1, 1)))
        app.choose(Language.ENGLISH)
        assertEquals(meanings.meaning(VerseKey(2, 255)), app.library.meaning(VerseKey(2, 255)))
    }

    @Test fun theSourcesPageCreditsThePublisherQuranEncAndTheVersion() {
        assertEquals(Source.MEANINGS, Source.sections.first().second[1])
        app.choose(Language.ENGLISH)
        val words = Source.MEANINGS.notes.joinToString(" ")
        for (needed in listOf("Rowwad Translation Center", "QuranEnc.com", "Version ${meanings.version}", "nothing changed")) assertTrue(needed, needed in words)
        assertEquals(listOf("https://quranenc.com/en/browse/english_rwwad", "https://quranenc.com/en/home/api/"), Source.MEANINGS.links.map { it.second })
        shot("en-source-meanings") { SourceDetailScreen("meanings") }
        assertEquals(emptyList<String>(), arabicLeft())
    }

    @Test fun theSourcesPageInArabic() {
        shot("source-meanings") { SourceDetailScreen("meanings") }
        assertTrue(texts().any { "مركز رواد الترجمة" in it && "QuranEnc.com" in it })
    }

    @Test fun theVerseToolsShowTheMeaningInEnglish() {
        app.choose(Language.ENGLISH)
        shot("en-reader-meaning") { ReaderScreen(42, VerseKey(2, 255), isTabHome = false) }
        touch(0.5f, 0.3f)
        compose.waitUntil(10_000) { compose.onAllNodesWithText("Meaning ·", substring = true).fetchSemanticsNodes().isNotEmpty() }
        again("en-reader-meaning")
        val shown = texts()
        val verse = quran.page(42).first { v -> meanings.meaning(v.key)!!.text in shown }
        assertTrue(shown.any { it.startsWith("Meaning · Al-Baqarah ${verse.key.ayah}") })
        assertTrue(meanings.credit in shown)
        // Lower on the page, the meaning goes above.
        touch(0.5f, 0.3f)
        touch(0.5f, 0.72f)
        compose.waitUntil(10_000) { compose.onAllNodesWithText("Meaning ·", substring = true).fetchSemanticsNodes().isNotEmpty() }
        again("en-reader-meaning-low")
    }

    @Test fun inArabicTheVerseToolsAreAsBefore() {
        shot("reader-no-meaning") { ReaderScreen(42, VerseKey(2, 255), isTabHome = false) }
        touch(0.5f, 0.3f)
        compose.mainClock.advanceTimeBy(500)
        again("reader-no-meaning")
        assertTrue(texts().none { it.startsWith("المعنى") || "Rowwad" in it })
    }

    @Test fun foundVersesHaveTheirMeaningInEnglish() {
        app.choose(Language.ENGLISH)
        shot("en-search-meaning") { QuranSearchScreen() }
        compose.onNode(hasSetTextAction()).performTextInput("الصمد")
        compose.waitUntil(10_000) { compose.onAllNodes(hasText("Allah, the Eternal Refuge[1].", substring = true)).fetchSemanticsNodes().isNotEmpty() }
        again("en-search-meaning")
    }

    private fun touch(x: Float, y: Float) {
        compose.onRoot().performTouchInput { down(Offset(width * x, height * y)); up() }
        compose.waitForIdle()
    }

    private fun texts(): List<String> = compose.onAllNodes(isRoot(), useUnmergedTree = true).fetchSemanticsNodes().flatMap(::words)

    private fun arabicLeft() = texts().distinct().filter { arabic in it }

    private fun words(node: SemanticsNode): List<String> =
        (node.config.getOrElseNullable(SemanticsProperties.Text) { null }?.map { it.text } ?: emptyList()) + node.children.flatMap(::words)
}
