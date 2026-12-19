package com.saudux.waqar

import android.content.ClipboardManager
import android.database.sqlite.SQLiteDatabase
import android.graphics.Bitmap
import android.graphics.Canvas
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.TouchInjectionScope
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isHeading
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipe
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.TextMeasurer
import androidx.compose.ui.text.TextPainter
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.unit.Constraints
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.DeepLink
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.WaqarRoot
import com.saudux.waqar.ui.quran.MushafBlock
import com.saudux.waqar.ui.quran.MushafLines
import com.saudux.waqar.ui.quran.QuranIndexScreen
import com.saudux.waqar.ui.quran.QuranScreen
import com.saudux.waqar.ui.quran.QuranSearchScreen
import com.saudux.waqar.ui.quran.ReaderScreen
import com.saudux.waqar.ui.quran.readerStyle
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.robolectric.annotation.Config

private val checkedPages = listOf(1, 2, 42, 187, 293) + (591..604)
private val scales = listOf("small" to 0.88f, "default" to 1f, "largest" to 1.3f)

class QuranScreensTest : Shots() {
    private val quran get() = app.library.quran!!

    // The text

    /** Read past `QuranStore`, so a fault in it or in the blocks would show. */
    @Test fun everyPageHasExactlyTheDatabasesVerses() {
        val file = app.noBackupFilesDir.listFiles()!!.single { it.name.startsWith("waqar_hafs-") && it.name.endsWith(".sqlite") }
        val pages = HashMap<Int, MutableList<Pair<VerseKey, String>>>()
        SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READONLY).use { db ->
            db.rawQuery("SELECT page, sura, aya, uthmani FROM verse ORDER BY sura, aya", null).use {
                while (it.moveToNext()) pages.getOrPut(it.getInt(0)) { mutableListOf() }.add(VerseKey(it.getInt(1), it.getInt(2)) to it.getString(3))
            }
        }
        assertEquals((1..604).toSet(), pages.keys)
        for ((page, expected) in pages) {
            val blocks = MushafBlock.of(quran.page(page))
            assertEquals("page $page", expected.map { it.first }, blocks.flatMap { b -> b.verses.map { it.key } })
            assertEquals("page $page", expected.joinToString(" ") { it.second }, blocks.joinToString(" ") { it.text }.replace("\u2060", ""))
            for (block in blocks) {
                assertEquals("a first verse always starts a block", block.heading != null, block.verses.any { it.key.ayah == 1 })
                for (verse in block.verses) {
                    val range = block.range(verse.key)!!
                    assertEquals(QuranStore.displayText(verse.uthmani), block.text.substring(range))
                    assertEquals(verse, block.verseAt(range.first)); assertEquals(verse, block.verseAt(range.last))
                }
            }
        }
    }

    /**
     * The iPhone puts marks in the wrong place at line ends. Here words are drawn again alone, at the place
     * `MushafLines` gives, and must leave the same ink as in the page: marks, taps and highlight are all right.
     */
    @Test fun marksAtLineEndsAreWhereTheyBelong() {
        lateinit var measurer: TextMeasurer
        lateinit var density: Density
        compose.setContent { measurer = rememberTextMeasurer(0); density = LocalDensity.current }
        compose.waitForIdle()
        val width = with(density) { 330.dp.roundToPx() }
        var words = 0
        val bad = mutableListOf<String>()
        for ((name, scale) in scales) for (page in if (scale == 1f) (1..604).toList() else checkedPages) {
            for (block in MushafBlock.of(quran.page(page))) {
                val style = readerStyle(scale)
                val lines = measurer.measure(block.text, style, constraints = Constraints.fixedWidth(width))
                val where = "page $page $name"
                assertEquals(where, block.text.length, lines.getLineEnd(lines.lineCount - 1))
                assertFalse(where, lines.hasVisualOverflow)
                for (line in 0 until lines.lineCount) {
                    assertTrue("$where line $line", lines.getLineLeft(line) >= -1f && lines.getLineRight(line) <= width + 1f)
                    assertTrue("$where line $line", line == 0 || lines.getLineTop(line) >= lines.getLineBottom(line - 1) - 0.5f)
                    assertFalse("$where line $line starts with a verse mark", block.text.substring(lines.getLineStart(line)).startsWith("\u2060"))
                }
                // On the pages that are also looked at, every word; elsewhere the first and last of each line.
                val (checked, wrong) = InkCheck(MushafLines(block, lines), measurer, style, everyWord = page in checkedPages).run()
                words += checked
                bad += wrong.map { "$where $it" }
            }
        }
        println("line-end words compared: $words, different: ${bad.size}")
        assertTrue(bad.take(20).joinToString("\n"), bad.isEmpty())
        assertTrue(words > 20_000)
    }

    /** Pictures of whole pages to look at, on a very tall phone, with the same checks on the real screen. */
    @Config(qualifiers = "ar-rSA-w390dp-h2600dp-port-xhdpi")
    @Test fun wholePages() {
        var page by mutableIntStateOf(1)
        app.prefs.readerFontScale.value = "0.88"
        shot("quran-page-001-small") { key(page) { ReaderScreen(page, null, false) } }
        for ((name, scale) in scales) for (number in checkedPages) {
            app.prefs.readerFontScale.value = scale.toString()
            page = number
            again("quran-page-${number.toString().padStart(3, '0')}-$name")
            val shown = paragraphs()
            val expected = MushafBlock.of(quran.page(number)).map { it.text }
            assertEquals("page $number $name", expected, shown.map { it.layoutInput.text.text })
            for (lines in shown) { assertFalse(lines.hasVisualOverflow); assertEquals(expected.first { it == lines.layoutInput.text.text }.length, lines.getLineEnd(lines.lineCount - 1)) }
            val headings = quran.page(number).filter { it.key.ayah == 1 }.map { it.key.surah }
            for (surah in headings) assertTrue("heading $surah", compose.onAllNodesWithText(quran.surah(surah)!!.title).fetchSemanticsNodes().isNotEmpty())
            assertEquals("basmalas on $number", headings.count(quran::showsBasmalaBefore), compose.onAllNodesWithText(quran.basmala).fetchSemanticsNodes().size)
        }
    }

    // Reading

    @Test fun aDragToTheRightOpensTheNextPageAndSavesItsVerse() {
        openReader(Screen.Reader(42, VerseKey(2, 255)))
        assertEquals(VerseKey(2, 255), position()); assertEquals(42, app.session.readingPosition!!.page)
        drag(0.2f, 0.8f); assertPage(43); assertEquals(quran.page(43).first().key, position())
        drag(0.8f, 0.2f); drag(0.8f, 0.2f); assertPage(41); assertEquals(quran.page(41).first().key, position())
        drag(0.5f, 0.58f); assertPage(41)
        compose.onRoot().performTouchInput { swipe(Offset(centerX, height * 0.7f), Offset(centerX + 100f, height * 0.3f)) }
        compose.waitForIdle(); assertPage(41)
        assertEquals("turning pages never counts one", 0, app.session.confirmedPages)
    }

    @Test fun theMushafEndsAtItsFirstAndLastPages() {
        openReader(Screen.Reader(1)); drag(0.8f, 0.2f); assertPage(1)
        compose.runOnUiThread { router.open(DeepLink.parse("waqar://quran/page/604")!!, null) }
        compose.waitForIdle(); assertPage(604); drag(0.2f, 0.8f); assertPage(604)
        assertEquals(VerseKey(112, 1), position())
        again("quran-reader-link-604")
    }

    @Test fun aVerseIsSavedBookmarkedAndCopied() {
        openReader(Screen.Reader(42))
        assertEquals(quran.page(42).first().key, position())
        tapVerse(VerseKey(2, 255))
        compose.onNodeWithText("${quran.surah(2)!!.title} — الآية 255").assertIsDisplayed()
        again("quran-reader-verse-actions")
        compose.onNodeWithText("نسخ").performClick()
        compose.onNodeWithText("نُسخت").assertIsDisplayed()
        assertEquals("${quran.verse(VerseKey(2, 255))!!.uthmani} [${quran.surah(2)!!.title}: 255]",
            app.getSystemService(ClipboardManager::class.java).primaryClip!!.getItemAt(0).text.toString())
        compose.onNodeWithText("حفظ الموضع").performClick()
        assertEquals(VerseKey(2, 255), position())
        tapVerse(VerseKey(2, 254), long = true)
        compose.onNodeWithText("علامة").performClick()
        compose.onNodeWithContentDescription("إضافة علامة مرجعية لهذه الصفحة").performClick()
        compose.waitForIdle()
        assertEquals(listOf(254, 253), app.session.bookmarks.map { it.position.ayah })
        compose.onNodeWithContentDescription("إضافة علامة مرجعية لهذه الصفحة").performClick()
        assertEquals("the same verse is not added twice", 2, app.session.bookmarks.size)
        tapVerse(VerseKey(2, 256)); tapVerse(VerseKey(2, 256))
        compose.onNodeWithText("حفظ الموضع").assertDoesNotExist()
    }

    @Test fun onlyTheUserConfirmsAKhatmaPage() {
        openReader(Screen.Reader(187))
        compose.onNodeWithContentDescription("تأكيد إتمام قراءة هذه الصفحة").performClick()
        compose.onNodeWithText("هل أتممت قراءة الصفحة 187 بالفعل؟").assertIsDisplayed()
        compose.onNodeWithText("إلغاء").performClick()
        assertEquals(0, app.session.confirmedPages)
        compose.onNodeWithContentDescription("تأكيد إتمام قراءة هذه الصفحة").performClick()
        compose.onNodeWithText("نعم، أتممت قراءتها").performClick()
        assertTrue(app.session.isKhatmaConfirmed(187)); assertEquals(1, app.session.confirmedPages)
        again("quran-reader-confirmed")
        compose.onNodeWithContentDescription("الصفحة مؤكدة في الختمة").performClick()
        compose.onNodeWithText("نعم، تراجع عن التأكيد").performClick()
        assertEquals(0, app.session.confirmedPages)
    }

    @Test fun theTextSizeIsKept() {
        openReader(Screen.Reader(2))
        val before = paragraphs().single().layoutInput.style.fontSize
        compose.onNodeWithContentDescription("أدوات أخرى").performClick()
        compose.onNodeWithText("أكبر").performClick()
        compose.waitForIdle()
        assertEquals("1.3", app.prefs.readerFontScale.value)
        assertEquals(before.value * 1.3f, paragraphs().single().layoutInput.style.fontSize.value, 0.01f)
        assertEquals("1.3", com.saudux.waqar.data.Prefs(app).readerFontScale.value)
    }

    @Test fun theTabOpensOnTheMushafWithAMenuInsteadOfBack() {
        app.session.saveReadingPosition(VerseKey(18, 10), 294)
        router.quranHome = { app.session.readingPosition!!.let { Screen.Reader(it.page, VerseKey(it.surah, it.ayah), isTabHome = true) } }
        shot("quran-tab-home") { WaqarRoot(router) }
        compose.onNode(hasText("القرآن") and SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.Tab)).performClick()
        compose.waitForIdle()
        assertPage(294); assertEquals(VerseKey(18, 10), position())
        again("quran-tab-home")
        compose.onNodeWithContentDescription("رجوع").assertDoesNotExist()
        compose.onNodeWithContentDescription("قائمة المصحف").performClick()
        compose.waitForIdle()
        compose.onNodeWithText("تابع القراءة").assertIsDisplayed()
    }

    /** The page turned to is kept under the search, and forgotten when the reader is closed. */
    @Test fun aReaderReturnsToItsPageButOpensAgainAtItsOwn() {
        openReader(Screen.Reader(42, VerseKey(2, 255)))
        drag(0.2f, 0.8f); drag(0.2f, 0.8f); assertPage(44)
        compose.runOnUiThread { router.push(Screen.QuranSearch) }; compose.waitForIdle()
        compose.runOnUiThread { router.back() }; compose.waitForIdle()
        assertPage(44)
        compose.runOnUiThread { router.back() }; compose.waitForIdle()
        compose.runOnUiThread { router.push(Screen.Reader(42, VerseKey(2, 255))) }; compose.waitForIdle()
        assertPage(42)
    }

    @Test fun readingContinuesAtTheFocusedVerse() {
        app.prefs.readerFontScale.value = "1.3"
        for (key in listOf(VerseKey(2, 5), VerseKey(2, 283), VerseKey(67, 1), VerseKey(55, 60), VerseKey(114, 4))) {
            val verse = quran.verse(key)!!
            openReader(Screen.Reader(verse.page, key))
            val block = MushafBlock.of(quran.page(verse.page)).first { it.range(key) != null }
            val node = paragraph(block)
            val lines = layout(node)
            val line = lines.getLineForOffset(block.range(key)!!.first)
            val top = node.fetchSemanticsNode().positionInRoot.y + lines.getLineTop(line)
            val height = lines.getLineBottom(line) - lines.getLineTop(line)
            val window = compose.onRoot().fetchSemanticsNode().size.height
            assertTrue("$key starts at $top of $window", top > 100f && top + height < window - 300f)
            if (key == VerseKey(67, 1)) { compose.onNode(hasText(quran.surah(67)!!.title) and isHeading()).assertIsDisplayed(); again("quran-reader-surah-start") }
            if (key == VerseKey(114, 4)) again("quran-reader-focus-last")
        }
    }

    // The menu, the index and the search

    @Test fun menu() {
        app.session.addBookmark("${quran.surah(18)!!.title} — الآية 10", VerseKey(18, 10), 294)
        app.session.confirmKhatma(1)
        shot("quran-menu") { QuranScreen() }
        compose.onNodeWithText("تأكيد إتمام قراءة الصفحة").performScrollTo()
        again("quran-menu-khatma")
        compose.onNodeWithContentDescription("الصفحة التالية").performClick()
        compose.onNodeWithText("تأكيد إتمام قراءة الصفحة").performClick()
        compose.onNodeWithText("هل أتممت قراءة الصفحة 43 بالفعل؟").assertIsDisplayed()
        compose.onNodeWithText("نعم، أتممت قراءتها").performClick()
        assertTrue(app.session.isKhatmaConfirmed(43)); assertEquals(2, app.session.confirmedPages)
        compose.onNodeWithText("آية اليوم").performScrollTo()
        again("quran-menu-end")
        compose.onNodeWithContentDescription("حذف العلامة ${quran.surah(18)!!.title} — الآية 10").performScrollTo().performClick()
        compose.onNodeWithText("إلغاء").performClick(); assertEquals(1, app.session.bookmarks.size)
        compose.onNodeWithContentDescription("حذف العلامة ${quran.surah(18)!!.title} — الآية 10").performClick()
        compose.onNodeWithText("حذف").performClick(); assertEquals(0, app.session.bookmarks.size)
        compose.onNodeWithText("التلاوات").performScrollTo().performClick()
        compose.waitForIdle()
        assertEquals("listening", app.prefs.quranMode.value)
        again("quran-menu-listening")
    }

    @Test fun menuAtNight() = shot("quran-menu-olive", Look.OLIVE) { QuranScreen() }
    @Test fun menuInCharcoal() = shot("quran-menu-charcoal", Look.CHARCOAL) { QuranScreen() }
    @Test fun readerAtNight() = shot("quran-reader-night", Look.CHARCOAL) { ReaderScreen(42, VerseKey(2, 255), isTabHome = true) }

    @Test fun largePhoneText() {
        var screen by mutableIntStateOf(0)
        shot("quran-huge-menu") {
            CompositionLocalProvider(LocalDensity provides Density(LocalDensity.current.density, 2f)) {
                when (screen) { 0 -> QuranScreen(); 1 -> ReaderScreen(604, null, false); 2 -> QuranIndexScreen(); else -> QuranSearchScreen() }
            }
        }
        screen = 1; again("quran-huge-reader"); tapVerse(quran.page(604).first().key); again("quran-huge-reader-actions")
        screen = 2; again("quran-huge-index")
        screen = 3; again("quran-huge-search")
    }

    @Test fun theSliderAndTheSizesOpen() {
        shot("quran-reader") { ReaderScreen(42, VerseKey(2, 255), isTabHome = false) }
        compose.onNodeWithContentDescription("الصفحة 42، ${quran.surah(2)!!.title}").performClick()
        again("quran-reader-slider")
        compose.onNodeWithContentDescription("الانتقال إلى صفحة").performTouchInput { swipe(Offset(width * 0.93f, centerY), Offset(width * 0.5f, centerY)) }
        compose.waitForIdle()
        assertTrue("the slider runs from the right: ${app.session.readingPosition!!.page}", app.session.readingPosition!!.page in 250..330)
        compose.onNodeWithContentDescription("أدوات أخرى").performClick()
        compose.waitForIdle()
        compose.onNodeWithText("متوسط").assertIsDisplayed(); compose.onNodeWithText("بحث").assertIsDisplayed()
    }

    @Test fun index() {
        shot("quran-index") { QuranIndexScreen() }
        compose.onNodeWithText(quran.surah(2)!!.title).performClick()
        assertEquals(Screen.Reader(2, VerseKey(2, 1)), router.stack(router.tab).last())
        compose.onNodeWithText("الأجزاء").performClick()
        again("quran-index-juz")
        compose.onNodeWithText("الجزء 2").performClick()
        assertEquals(Screen.Reader(22, VerseKey(2, 142)), router.stack(router.tab).last())
    }

    @Test fun indexAtNight() = shot("quran-index-charcoal", Look.CHARCOAL) { QuranIndexScreen() }

    @Test fun search() {
        shot("quran-search") { QuranSearchScreen() }
        val field = compose.onNode(hasSetTextAction())
        field.performTextInput("ا"); compose.onNodeWithText("النتائج", substring = true).assertDoesNotExist()
        field.performTextInput("لله لا اله الا هو الحي القيوم")
        again("quran-search-results")
        compose.onNodeWithText("النتائج: 2").assertIsDisplayed()
        compose.onNodeWithText("الآية 255", substring = true).performClick()
        assertEquals(Screen.Reader(42, VerseKey(2, 255)), router.stack(router.tab).last())
        field.performTextInput("zz")
        compose.onNodeWithText("لا توجد نتائج مطابقة.").assertIsDisplayed()
        again("quran-search-none")
    }

    // Helpers

    private var rootIsShown = false

    private fun openReader(screen: Screen.Reader) {
        compose.runOnUiThread { router.open(WaqarTab.QURAN, screen) }
        if (!rootIsShown) { rootIsShown = true; shot("quran-reader-root") { WaqarRoot(router) } }
        compose.waitForIdle()
    }

    private fun position() = app.session.readingPosition!!.let { VerseKey(it.surah, it.ayah) }

    private fun assertPage(number: Int) {
        val names = quran.page(number).map { it.key.surah }.distinct().joinToString(" و") { quran.surah(it)!!.title }
        compose.onNodeWithContentDescription("الصفحة $number، $names").assertExists()
        assertEquals(MushafBlock.of(quran.page(number)).map { it.text }, paragraphs().map { it.layoutInput.text.text })
    }

    private fun drag(from: Float, to: Float) {
        compose.onRoot().performTouchInput { swipe(Offset(width * from, height * 0.4f), Offset(width * to, height * 0.42f), 250) }
        compose.waitForIdle()
    }

    private fun tapVerse(key: VerseKey, long: Boolean = false) {
        val block = MushafBlock.of(quran.page(quran.verse(key)!!.page)).first { it.range(key) != null }
        val node = paragraph(block)
        val box = MushafLines(block, layout(node)).boxes(block.range(key)!!).first()
        // The first box's left end: the part furthest from where Android wrongly says the letters are.
        val point = Offset(box.left + 6f, box.center.y)
        val at: TouchInjectionScope.() -> Unit = { if (long) longClick(point) else { down(point); up() } }
        node.performTouchInput(at)
        compose.waitForIdle()
    }

    private val isParagraph = SemanticsMatcher("a paragraph of the mushaf") {
        it.config.getOrNull(SemanticsProperties.StateDescription)?.contains("، الآيات ") == true
    }

    private fun paragraphs(): List<TextLayoutResult> =
        compose.onAllNodes(isParagraph).let { all -> List(all.fetchSemanticsNodes().size) { layout(all[it]) } }

    private fun paragraph(block: MushafBlock) = compose.onNode(isParagraph and SemanticsMatcher("this block") {
        it.config.getOrNull(SemanticsProperties.Text)?.joinToString("") { part -> part.text } == block.text
    })

    private fun layout(node: SemanticsNodeInteraction): TextLayoutResult {
        val results = mutableListOf<TextLayoutResult>()
        compose.runOnUiThread { node.fetchSemanticsNode().config[SemanticsActions.GetTextLayoutResult].action!!(results) }
        return results.single()
    }
}

/** Compares the ink of words in a laid out page with the same words drawn alone at the same place. */
private class InkCheck(private val places: MushafLines, private val measurer: TextMeasurer, style: TextStyle, private val everyWord: Boolean) {
    private val lines = places.layout
    private val text = places.block.text
    private val style = style.copy(textAlign = androidx.compose.ui.text.style.TextAlign.Start)
    private val width = lines.size.width

    /** How many words were compared, and what was wrong with those that differ. */
    fun run(): Pair<Int, List<String>> {
        val page = ink(lines, 0f, 0f, lines.size.height)
        var count = 0
        val wrong = mutableListOf<String>()
        for (line in 0 until lines.lineCount) {
            val start = lines.getLineStart(line)
            val end = lines.getLineEnd(line, visibleEnd = true)
            val breaks = listOf(start - 1) + (start until end).filter { text[it] == ' ' } + end
            val inLine = breaks.zipWithNext { space, next -> space + 1 to next }
            val top = lines.getLineTop(line).toInt()
            val height = (lines.getLineBottom(line).toInt() - top).coerceAtMost(lines.size.height - top)
            for ((from, to) in if (everyWord) inLine else setOf(inLine.first(), inLine.last())) {
                count++
                val alone = measurer.measure(text.substring(from, to), style)
                val shift = places.x(from, line) - alone.getLineRight(0)
                val word = ink(alone, shift, lines.getLineBaseline(line) - alone.getLineBaseline(0) - top, height)
                // From the word's inner edge out to the edge of the page there is nothing but this word.
                val own = (if (to == end) 0 else (alone.getLineLeft(0) + shift).toInt() + 2) until (if (from == start) width else (alone.getLineRight(0) + shift).toInt() - 2)
                var lost = 0
                var extra = 0
                for (y in 1 until height - 1) for (x in 1 until width - 1) {
                    val here = word[y * width + x]
                    val there = page[(y + top) * width + x]
                    if (here > 170 && !near(page, x, y + top)) lost++
                    if (there > 170 && x in own && !near(word, x, y)) extra++
                }
                if (lost > 0 || extra > 0) wrong += "line $line «${text.substring(from, to)}»: $lost points lost, $extra extra"
            }
        }
        return count to wrong
    }

    private fun near(ink: IntArray, x: Int, y: Int): Boolean {
        for (dy in -1..1) for (dx in -1..1) {
            val at = (y + dy) * width + x + dx
            if (at in ink.indices && ink[at] > 40) return true
        }
        return false
    }

    private fun ink(layout: TextLayoutResult, x: Float, y: Float, height: Int): IntArray {
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap).apply { translate(x, y) }
        TextPainter.paint(androidx.compose.ui.graphics.Canvas(canvas), layout)
        val pixels = IntArray(width * height)
        bitmap.getPixels(pixels, 0, width, 0, 0, width, height)
        bitmap.recycle()
        for (i in pixels.indices) pixels[i] = pixels[i] ushr 24
        return pixels
    }
}
