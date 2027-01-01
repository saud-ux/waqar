package com.saudux.waqar

import android.content.ClipboardManager
import android.database.sqlite.SQLiteDatabase
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.click
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isHeading
import androidx.compose.ui.test.isRoot
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextClearance
import androidx.compose.ui.test.performTextInput
import com.github.takahirom.roborazzi.captureRoboImage
import androidx.compose.foundation.layout.padding
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipe
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.DeepLink
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.ReaderMushaf
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.WaqarRoot
import com.saudux.waqar.ui.quran.Leaf
import com.saudux.waqar.ui.quran.MushafInk
import com.saudux.waqar.ui.quran.MushafPages
import com.saudux.waqar.ui.quran.PageTurning
import com.saudux.waqar.ui.quran.KhatmaBook
import com.saudux.waqar.ui.quran.MarksList
import com.saudux.waqar.ui.quran.QuranFinder
import com.saudux.waqar.ui.quran.smallPages
import com.saudux.waqar.ui.quran.QuranScreen
import com.saudux.waqar.ui.quran.QuranSearchScreen
import com.saudux.waqar.ui.quran.ReaderInk
import com.saudux.waqar.ui.quran.ReaderScreen
import com.saudux.waqar.ui.quran.VerseRing
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.robolectric.annotation.Config

private val checkedPages = listOf(1, 2, 42, 187, 293) + (591..604)
private val scales = listOf("small" to 0.88f, "default" to 1f, "largest" to 1.3f)

class QuranScreensTest : Shots() {
    private val quran get() = app.library.quran!!

    // The text

    /** Read past `QuranStore`, so a fault in it or in the page would show. What is checked is what is drawn. */
    @Test fun everyPageDrawsExactlyTheDatabasesVerses() {
        val file = app.noBackupFilesDir.listFiles()!!.single { it.name.startsWith("waqar_hafs-") && it.name.endsWith(".sqlite") }
        val expected = HashMap<Int, MutableList<String>>()
        SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READONLY).use { db ->
            db.rawQuery("SELECT page, uthmani FROM verse ORDER BY sura, aya", null).use {
                while (it.moveToNext()) expected.getOrPut(it.getInt(0)) { mutableListOf() }.add(it.getString(1))
            }
        }
        assertEquals((1..604).toSet(), expected.keys)
        val phones = listOf("phone" to pages(390f, 700f, 1f), "small phone" to pages(320f, 480f, 1f), "largest" to pages(390f, 700f, 1.3f))
        val smallest = HashMap<String, Float>()
        for ((name, pages) in phones) for (page in 1..604) {
            val sheet = pages.sheet(page)
            assertEquals("page $page $name", expected[page]!!.joinToString(" "), sheet.screens.flatMap { it.pieces }.joinToString(" ") { it.text })
            smallest[name] = minOf(smallest[name] ?: 99f, sheet.size)
            if (name == "phone") assertEquals("page $page", 1, sheet.screens.size)
        }
        println("smallest text: $smallest")
        assertTrue("$smallest", smallest["phone"]!! >= 15f)
    }

    /** The iPhone put marks in the wrong place at line ends. Here a word alone must leave the same ink as in its verse. */
    @Test fun aWordDrawnAloneIsTheWordInItsVerse() {
        val ink = MushafInk(WaqarFonts.mushafFace())
        var count = 0
        for (verse in (1..114).flatMap(quran::surahVerses)) {
            val words = verse.uthmani.split(' ')
            val alone = words.sumOf { ink.width(it).toDouble() } + (words.size - 1) * ink.font.space
            assertEquals("${verse.key}", ink.width(verse.uthmani).toDouble(), alone, 0.02 * words.size)
            count += words.size
        }
        println("words measured alone and in their verse: $count")
        assertTrue(count > 80_000)
    }

    /** Pictures of whole pages to look at, and nothing of a page is drawn outside it. */
    @Test fun wholePages() {
        adjustable()
        var page by mutableIntStateOf(1)
        shot("quran-page-001-default") { key(page) { ReaderScreen(page, null, false) } }
        for ((name, scale) in scales) for (number in if (name == "default") checkedPages else listOf(2, 42, 604)) {
            app.prefs.readerFontScale.value = scale.toString()
            page = number
            compose.waitForIdle(); readAlone()
            again("quran-page-${number.toString().padStart(3, '0')}-$name")
            val headings = screen(Leaf(number)).headings.map { it.surah }
            for (surah in headings) assertTrue("heading $surah", compose.onAllNodes(isHeading()).fetchSemanticsNodes().any { quran.surah(surah)!!.title in it.config[SemanticsProperties.ContentDescription] })
        }
    }

    @Config(qualifiers = "ar-rSA-w360dp-h592dp-port-xhdpi")
    @Test fun wholePagesOnASmallPhone() {
        var page by mutableIntStateOf(42)
        shot("quran-page-small-phone-042") { key(page) { ReaderScreen(page, null, false) } }
        readAlone(); again("quran-page-small-phone-042")
        page = 604; compose.waitForIdle(); readAlone(); again("quran-page-small-phone-604")
    }

    @Config(qualifiers = "ar-rSA-w844dp-h390dp-land-xhdpi")
    @Test fun wholePagesOnASide() {
        shot("quran-page-landscape") { ReaderScreen(42, null, false) }
        readAlone(); again("quran-page-landscape")
    }

    // Reading

    @Test fun aDragToTheRightOpensTheNextPageAndSavesItsVerse() {
        openReader(Screen.Reader(42, VerseKey(2, 255)))
        assertEquals(VerseKey(2, 255), position()); assertEquals(42, app.session.readingPosition!!.page)
        drag(0.2f, 0.8f); assertPage(43); assertEquals(quran.page(43).first().key, position())
        drag(0.8f, 0.2f); drag(0.8f, 0.2f); assertPage(41); assertEquals(quran.page(41).first().key, position())
        // A slow nudge is not a flick.
        compose.onRoot().performTouchInput { swipe(Offset(width * 0.5f, height * 0.4f), Offset(width * 0.6f, height * 0.4f), 1200) }
        compose.waitForIdle(); assertPage(41)
        compose.onRoot().performTouchInput { swipe(Offset(centerX, height * 0.7f), Offset(centerX + 100f, height * 0.3f)) }
        compose.waitForIdle(); assertPage(41)
        assertEquals("turning pages never counts one", 0, app.session.confirmedPages)
    }

    @Test fun aTapOnAnEdgeTurnsOnePageAndAFlickIsEnough() {
        openReader(Screen.Reader(42))
        fun tapEdge(label: String) { compose.onNodeWithContentDescription(label).performTouchInput { click(Offset(centerX, 300f)) }; compose.waitForIdle() }
        tapEdge("الصفحة التالية"); assertPage(43)
        tapEdge("الصفحة السابقة"); assertPage(42)
        again("quran-reader-edges")
        val root = compose.onRoot()
        // D296: a finger that stops before half the way leaves the page where it was, and one past it turns the page.
        fun pull(steps: Int) {
            root.performTouchInput { down(Offset(width * 0.2f, height * 0.4f)); repeat(steps) { moveBy(Offset(width * 0.02f, 0f)) } }
            compose.waitForIdle(); again("quran-reader-pulled-$steps")
            root.performTouchInput { advanceEventTime(500); move(); up() }; compose.waitForIdle()
        }
        pull(15); assertPage(42)
        pull(36); assertPage(43)
        // A short flick turns a single page, and so does a long one.
        root.performTouchInput { swipe(Offset(width * 0.6f, height * 0.4f), Offset(width * 0.42f, height * 0.4f), 60) }
        compose.waitForIdle(); assertPage(42)
        root.performTouchInput { swipe(Offset(width * 0.1f, height * 0.4f), Offset(width * 0.9f, height * 0.4f), 60) }
        compose.waitForIdle(); assertPage(43)
    }

    @Test fun quickPullsEachTurnAPageBeforeTheLastOneSettles() {
        openReader(Screen.Reader(42))
        compose.mainClock.autoAdvance = false
        repeat(5) {
            compose.onRoot().performTouchInput { swipe(Offset(width * 0.3f, height * 0.4f), Offset(width * 0.6f, height * 0.4f), 80) }
            compose.mainClock.advanceTimeBy(48)
        }
        compose.onRoot().captureRoboImage("build/shots/quran-reader-rolling.png")
        compose.mainClock.autoAdvance = true; compose.waitForIdle()
        assertPage(47)
    }

    /** The phone's own back gesture takes the finger away from the app, and a second finger may rest on an edge. */
    @Test fun aDragThatIsTakenAwayAndASecondFingerTurnNothing() {
        openReader(Screen.Reader(42)); readAlone()
        val root = compose.onRoot()
        root.performTouchInput { down(Offset(width * 0.1f, height * 0.4f)); repeat(8) { moveBy(Offset(width * 0.02f, 0f)) }; cancel() }
        compose.waitForIdle(); assertPage(42)
        root.performTouchInput {
            down(0, Offset(width * 0.4f, height * 0.4f)); repeat(8) { moveBy(0, Offset(width * 0.02f, 0f)) }
            down(1, Offset(width * 0.02f, height * 0.6f)); up(1)
            advanceEventTime(500); move(); up(0)
        }
        compose.waitForIdle(); assertPage(42)
    }

    /** At the mushaf's end, a page caught while it comes back stays under the finger. */
    @Test fun aPageThatGivesIsTakenWhereItIs() {
        for (moved in listOf(-0.8f, 0.1f, 0.5f)) assertEquals(moved, PageTurning.taken(PageTurning.give(moved)), 0.001f)
    }

    @Test fun largerTextTurnsThroughThePagesScreens() {
        adjustable(); app.prefs.readerFontScale.value = "1.3"
        openReader(Screen.Reader(42))
        val count = pages().sheet(42).screens.size
        assertTrue(count > 1)
        readAlone(); again("quran-reader-larger")
        repeat(count - 1) { drag(0.2f, 0.8f); assertPage(42) }
        assertEquals("the place is the screen's own verse", pages().sheet(42).screens.last().firstVerse, position())
        again("quran-reader-larger-last")
        drag(0.2f, 0.8f); assertPage(43); assertEquals(quran.page(43).first().key, position())
        // Back to the last screen of the page, not its first.
        drag(0.8f, 0.2f); assertPage(42); assertEquals(pages().sheet(42).screens.last().firstVerse, position())
        // The same words stay in view when the size changes.
        showControls()
        compose.onNodeWithContentDescription("أدوات أخرى").performClick(); compose.onNodeWithText("متوسط").performClick()
        compose.waitForIdle(); drag(0.2f, 0.8f); assertPage(43)
    }

    @Test fun theControlsLeaveThePageAloneAndComeWithATap() {
        openReader(Screen.Reader(42))
        val bookmark = "إضافة علامة مرجعية لهذه الصفحة"
        compose.onNodeWithContentDescription(bookmark).assertIsDisplayed()
        compose.mainClock.advanceTimeBy(3500); compose.waitForIdle()
        compose.onNodeWithContentDescription(bookmark).assertDoesNotExist(); assertPage(42)
        again("quran-reader-alone")
        showControls(); compose.onNodeWithContentDescription(bookmark).assertIsDisplayed()
        // They stay until they are sent away, and turning a page sends them away.
        compose.mainClock.advanceTimeBy(6000); compose.waitForIdle()
        compose.onNodeWithContentDescription(bookmark).assertIsDisplayed()
        drag(0.2f, 0.8f); assertPage(43); compose.onNodeWithContentDescription(bookmark).assertDoesNotExist()
        // A verse's circles take their place: above the finger, or below it near the top, and never off the screen.
        showControls()
        val verses = pages().screen(Leaf(43)).keys
        tapVerse(verses.last()); again("quran-ring-last"); compose.onNodeWithContentDescription(bookmark).assertDoesNotExist()
        compose.onNodeWithContentDescription("نسخ").assertIsDisplayed()
        tapVerse(verses.last()); compose.onNodeWithContentDescription("نسخ").assertDoesNotExist()
        tapVerse(verses.first()); again("quran-ring-first"); compose.onNodeWithContentDescription("حفظ الموضع").assertIsDisplayed()
    }

    @Test fun aPageTurnsForAFlickOrHalfTheWay() {
        assertEquals(listOf(1, -1, 0, 1, 0), listOf(0.1f to 2f, 0.1f to -2f, 0.4f to 0f, 0.6f to 0f, -0.4f to 0.1f).map { (moved, speed) -> PageTurning.target(moved, speed) })
        openReader(Screen.Reader(42)); again("quran-foot-buttons")
        readAlone(); again("quran-foot-number")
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
        again("quran-reader-verse-actions")
        press("نسخ"); compose.onNodeWithContentDescription("نُسخت").assertIsDisplayed(); again("quran-ring-copied")
        assertEquals("${quran.verse(VerseKey(2, 255))!!.uthmani} [${quran.surah(2)!!.title}: 255]",
            app.getSystemService(ClipboardManager::class.java).primaryClip!!.getItemAt(0).text.toString())
        // It says what it did for a moment, then leaves the page.
        compose.mainClock.advanceTimeBy(1500); compose.waitForIdle()
        compose.onNodeWithContentDescription("نسخ").assertDoesNotExist()
        tapVerse(VerseKey(2, 255)); press("حفظ الموضع")
        assertEquals(VerseKey(2, 255), position())
        tapVerse(VerseKey(2, 254), long = true)
        press("علامة"); compose.onNodeWithContentDescription("حُفظت العلامة").assertIsDisplayed(); again("quran-ring-bookmarked")
        showControls()
        compose.onNodeWithContentDescription("إضافة علامة مرجعية لهذه الصفحة").performClick()
        compose.waitForIdle()
        assertEquals(listOf(254, 253), app.session.bookmarks.map { it.position.ayah })
        // The same button takes it away again, and so does the verse's own.
        compose.onNodeWithContentDescription("إزالة العلامة المرجعية من هذه الصفحة").performClick()
        compose.waitForIdle()
        assertEquals(listOf(254), app.session.bookmarks.map { it.position.ayah })
        compose.onNodeWithContentDescription("إضافة علامة مرجعية لهذه الصفحة").assertExists()
        tapVerse(VerseKey(2, 254))
        again("quran-reader-verse-marked")
        press("إزالة العلامة"); compose.onNodeWithContentDescription("أُزيلت العلامة").assertIsDisplayed()
        assertTrue(app.session.bookmarks.isEmpty())
        tapVerse(VerseKey(2, 256)); tapVerse(VerseKey(2, 256))
        compose.onNodeWithContentDescription("حفظ الموضع").assertDoesNotExist()
        tapVerse(VerseKey(2, 256)); press("استماع")
        assertEquals(Screen.Recitations(), router.stack(WaqarTab.QURAN).last())
    }

    @Test fun theCirclesStayOnTheScreenAndApartWhereverTheFingerIs() {
        for (count in 2..5) for ((width, height) in listOf(280f to 520f, 320f to 480f, 390f to 700f, 700f to 320f)) for (x in 0..width.toInt() step 5) for (y in 0..height.toInt() step 5) {
            val places = VerseRing.places(Offset(x.toFloat(), y.toFloat()), width, height, count)
            val half = VerseRing.CIRCLE / 2
            for (it in places) assertTrue("$x, $y on $width x $height: $it", it.x in half..width - half && it.y in half..height - half)
            for (one in places.indices) for (two in one + 1 until places.size) assertTrue("$one $two", (places[two] - places[one]).getDistance() > VerseRing.CIRCLE)
        }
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
        adjustable()
        openReader(Screen.Reader(2))
        val before = pages().sheet(2).size
        showControls()
        compose.onNodeWithContentDescription("أدوات أخرى").performClick()
        compose.onNodeWithText("أكبر").performClick()
        compose.waitForIdle()
        assertEquals("1.3", app.prefs.readerFontScale.value)
        assertEquals(before * 1.3f, pages().sheet(2).size, 0.01f)
        assertEquals("1.3", com.saudux.waqar.data.Prefs(app).readerFontScale.value)
    }

    // The two mushafs (D253)

    @Test fun theMadinahMushafComesFirstAndHasNoTextSizes() {
        assertEquals("madinah", app.prefs.readerMushaf.value)
        openReader(Screen.Reader(42)); showControls(); openTools()
        compose.onNodeWithText("بحث").assertIsDisplayed()
        compose.onNode(hasText("المصحف") and isHeading()).assertIsDisplayed()
        compose.onNode(hasText("مصحف المدينة") and isChosen).assertIsDisplayed()
        compose.onNodeWithText("مصحف بخط متغيّر").assertIsDisplayed()
        assertEquals(0, compose.onAllNodes(hasText("مصحف بخط متغيّر") and isChosen).fetchSemanticsNodes().size)
        for (absent in listOf("حجم الخط", "صغير", "متوسط", "كبير", "أكبر")) compose.onNodeWithText(absent).assertDoesNotExist()
        compose.onAllNodes(isRoot())[1].captureRoboImage("build/shots/quran-reader-mushafs.png")
    }

    @Test fun theAdjustableMushafHasTheTextSizesAndIsKept() {
        openReader(Screen.Reader(42)); showControls()
        chooseMushaf("مصحف بخط متغيّر")
        assertEquals("adjustable", app.prefs.readerMushaf.value)
        assertEquals("adjustable", com.saudux.waqar.data.Prefs(app).readerMushaf.value)
        assertWholePage(42)
        openTools()
        compose.onNode(hasText("مصحف بخط متغيّر") and isChosen).assertIsDisplayed()
        compose.onNode(hasText("حجم الخط") and isHeading()).assertIsDisplayed()
        compose.onAllNodes(isRoot())[1].captureRoboImage("build/shots/quran-reader-mushafs-adjustable.png")
        compose.onNodeWithText("أكبر").performClick(); compose.waitForIdle()
        assertEquals("1.3", app.prefs.readerFontScale.value)
        assertTrue(pages().sheet(42).screens.size > 1); assertPage(42)
        // The Madinah mushaf shows the whole page again and keeps the size for the way back.
        chooseMushaf("مصحف المدينة")
        assertEquals("madinah", app.prefs.readerMushaf.value); assertEquals("1.3", app.prefs.readerFontScale.value)
        assertWholePage(42)
        openTools(); compose.onNodeWithText("حجم الخط").assertDoesNotExist(); compose.onNodeWithText("بحث").assertIsDisplayed()
        compose.onNodeWithText("مصحف بخط متغيّر").performClick(); compose.waitForIdle()
        assertTrue(pages().sheet(42).screens.size > 1); assertEquals(spoken(pages().sheet(42).screens.first().keys), shown())
    }

    /** Whoever had chosen a size before there were two mushafs goes on with it; everyone else starts in the Madinah mushaf. */
    @Test fun aSizeChosenBeforeTheTwoMushafsStaysInTheAdjustableOne() {
        val store = app.getSharedPreferences("waqar", android.content.Context.MODE_PRIVATE)
        fun first(scale: String?): String {
            store.edit().remove("waqar.reader.mushaf").apply { if (scale == null) remove("waqar.reader.fontScale") else putString("waqar.reader.fontScale", scale) }.commit()
            return com.saudux.waqar.data.Prefs(app).readerMushaf.value
        }
        assertEquals("madinah", first(null)); assertEquals("madinah", first("1.0")); assertEquals("madinah", first("1"))
        assertEquals("adjustable", first("1.3")); assertEquals("adjustable", first("0.88"))
        // Settled once: back at the usual size, the mushaf is still the one they had.
        store.edit().putString("waqar.reader.fontScale", "1.0").commit()
        assertEquals("adjustable", com.saudux.waqar.data.Prefs(app).readerMushaf.value)
        assertEquals("adjustable", store.getString("waqar.reader.mushaf", null))
    }

    @Test fun aSizeChosenBeforeOpensTheReaderWithItsSizes() {
        app.prefs.readerFontScale.value = "1.3"; app.prefs.readerMushaf.value = ReaderMushaf.first("1.3").key
        openReader(Screen.Reader(42))
        assertTrue(pages().sheet(42).screens.size > 1); assertEquals(spoken(pages().sheet(42).screens.first().keys), shown())
        showControls(); openTools()
        compose.onNode(hasText("مصحف بخط متغيّر") and isChosen).assertIsDisplayed()
        compose.onNode(hasText("أكبر") and isChosen).assertIsDisplayed()
    }

    /** Neither the size kept from the other mushaf nor the phone's own large text cuts a page of the Madinah mushaf. */
    @Test fun theMadinahMushafShowsEveryPageWholeWhateverTheSizes() {
        app.prefs.readerFontScale.value = "1.3"
        assertEquals("madinah", app.prefs.readerMushaf.value)
        var page by mutableIntStateOf(42)
        shot("quran-madinah-large-text-042") {
            CompositionLocalProvider(LocalDensity provides Density(LocalDensity.current.density, 2f)) { key(page) { ReaderScreen(page, null, false) } }
        }
        for (number in listOf(42, 2, 187, 293, 604)) {
            page = number; compose.waitForIdle()
            assertWholePage(number); assertEquals("page $number", 1, pages().sheet(number).screens.size)
        }
        again("quran-madinah-large-text-604")
        assertEquals("1.3", app.prefs.readerFontScale.value)
    }

    @Test fun switchingTheMushafStaysAtTheSameWords() {
        adjustable(); app.prefs.readerFontScale.value = "1.3"
        openReader(Screen.Reader(42))
        val last = pages().sheet(42).screens.last()
        repeat(pages().sheet(42).screens.size - 1) { drag(0.2f, 0.8f) }
        assertEquals(last.firstVerse, position())
        showControls(); chooseMushaf("مصحف المدينة")
        assertWholePage(42); assertEquals("the place is not moved", last.firstVerse, position())
        // And back: the screen that has those words, not the page's first.
        chooseMushaf("مصحف بخط متغيّر")
        assertEquals(spoken(last.keys), shown())
        // From the Madinah mushaf one turn is the next page.
        chooseMushaf("مصحف المدينة"); drag(0.2f, 0.8f); assertWholePage(43); assertEquals(quran.page(43).first().key, position())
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
        adjustable()
        for (scale in listOf("1", "1.3", "1.15")) for (key in listOf(VerseKey(2, 5), VerseKey(2, 283), VerseKey(67, 1), VerseKey(55, 60), VerseKey(114, 4))) {
            val verse = quran.verse(key)!!
            app.prefs.readerFontScale.value = scale
            openReader(Screen.Reader(verse.page, key))
            assertTrue("$key is on the screen at $scale", compose.onAllNodes(isParagraph).fetchSemanticsNodes().any { verse.imlaei in it.config[SemanticsProperties.ContentDescription].single() })
            if (key == VerseKey(67, 1)) { readAlone(); compose.onNode(hasContentDescription(quran.surah(67)!!.title) and isHeading()).assertIsDisplayed(); again("quran-reader-surah-start") }
            if (key == VerseKey(114, 4)) again("quran-reader-focus-last")
        }
    }

    // The menu, the index and the search

    @Test fun shelf() {
        val kahf = "${quran.surah(18)!!.title} — الآية 10"
        app.session.addBookmark(kahf, VerseKey(18, 10), 294); app.session.addBookmark("آخر", VerseKey(67, 1), 562)
        shot("quran-menu") { QuranScreen() }
        compose.onNodeWithText("البقرة").assertIsDisplayed(); compose.onNodeWithText("آخر موضع · الصفحة 42").assertIsDisplayed()
        compose.onNodeWithText("تابع القراءة").performClick()
        assertEquals(Screen.Reader(42, VerseKey(2, 255)), router.stack(router.tab).last())
        // A page at the side comes to the middle first, and opens with the next tap.
        compose.onNodeWithContentDescription("الكهف · الصفحة 294").performClick(); compose.waitForIdle()
        assertEquals(1, router.stack(router.tab).size)
        compose.onNodeWithText("الآية 10 · الصفحة 294").assertIsDisplayed(); again("quran-menu-mark")
        compose.onNodeWithContentDescription("الكهف · الصفحة 294").performClick()
        assertEquals(Screen.Reader(294, VerseKey(18, 10)), router.stack(router.tab).last())
        // Its ribbon takes it away, and it can come back to the same place.
        compose.onNodeWithContentDescription("حذف العلامة $kahf").performClick(); compose.waitForIdle()
        assertEquals(listOf(67), app.session.bookmarks.map { it.position.surah }); again("quran-menu-removed")
        compose.onNodeWithText("تراجع").performClick(); compose.waitForIdle()
        assertEquals(listOf(18, 67), app.session.bookmarks.map { it.position.surah })
        compose.onNodeWithContentDescription("التلاوات").performClick(); compose.waitForIdle()
        assertEquals("listening", app.prefs.quranMode.value)
        again("quran-menu-listening")
    }

    @Test fun theThreeButtonsOpenTheirSheets() {
        app.session.addBookmark("علامة", VerseKey(18, 10), 294)
        compose.setContent { com.saudux.waqar.ui.WaqarTheme { CompositionLocalProvider(com.saudux.waqar.ui.LocalRouter provides router) { QuranScreen() } } }
        compose.onNodeWithText("الفهرس").performClick(); compose.waitForIdle()
        compose.onNodeWithText("آل عمران").performClick(); compose.waitForIdle()
        assertEquals(Screen.Reader(50, VerseKey(3, 1)), router.stack(router.tab).last())
        compose.onNodeWithText("العلامات").performClick(); compose.waitForIdle()
        compose.onNodeWithText("العلامات المرجعية").assertExists()
        compose.onAllNodesWithContentDescription("حذف العلامة علامة")[1].performClick(); compose.waitForIdle()
        assertTrue(app.session.bookmarks.isEmpty())
        compose.onNodeWithText("تراجع").performClick(); compose.waitForIdle(); assertEquals(1, app.session.bookmarks.size)
        compose.onNodeWithText("الآية 10 · الصفحة 294").performClick(); compose.waitForIdle()
        assertEquals(Screen.Reader(294, VerseKey(18, 10)), router.stack(router.tab).last())
        compose.onNodeWithText("الختمة").performClick(); compose.waitForIdle()
        compose.onNodeWithText("0 من 604 · بقي 604 صفحات").assertExists()
    }

    @Test fun nothingIsMarkedOrReadYet() {
        app.session.bookmarks.forEach { app.session.removeBookmark(it.id) }
        shot("quran-marks-none") { MarksList(quran, app.session, {}, {}) }
    }

    @Test fun marks() {
        for ((surah, ayah, page) in listOf(Triple(18, 10, 294), Triple(2, 286, 49), Triple(112, 4, 604))) app.session.addBookmark("علامة", VerseKey(surah, ayah), page)
        shot("quran-marks") { MarksList(quran, app.session, {}, {}) }
    }

    @Test fun khatma() {
        for (page in 1..84) app.session.confirmKhatma(page)
        shot("quran-khatma") { androidx.compose.foundation.layout.Box(androidx.compose.ui.Modifier.padding(18.dp)) { KhatmaBook(quran, app.session) } }
        compose.onNodeWithContentDescription("الصفحة 85").performClick(); compose.waitForIdle()
        assertTrue(app.session.isKhatmaConfirmed(85)); compose.onNodeWithContentDescription("الصفحة 85").assertExists()
        compose.onNodeWithContentDescription("الصفحة 85").performClick(); compose.waitForIdle(); assertTrue(!app.session.isKhatmaConfirmed(85))
        compose.onNodeWithContentDescription("الصفحة 86").performClick(); compose.waitForIdle()
        // Both ticked: the leaf turns by itself to the next two.
        compose.mainClock.autoAdvance = false
        compose.onNodeWithContentDescription("الصفحة 85").performClick()
        for ((name, time) in listOf("a" to 640L, "b" to 120L, "c" to 160L)) { compose.mainClock.advanceTimeBy(time); compose.onRoot().captureRoboImage("build/shots/quran-khatma-turn-$name.png") }
        compose.mainClock.autoAdvance = true; compose.waitForIdle()
        compose.onNodeWithContentDescription("الصفحة 87").assertExists(); compose.onNodeWithText("86 من 604 · بقي 518 صفحة").assertExists()
        again("quran-khatma-next")
        compose.onNodeWithContentDescription("الصفحتان السابقتان").performClick(); compose.waitForIdle(); compose.onNodeWithContentDescription("الصفحة 86").assertExists()
    }

    @Test fun theKhatmaEnds() {
        for (page in 1..604) app.session.confirmKhatma(page)
        shot("quran-khatma-done") { androidx.compose.foundation.layout.Box(androidx.compose.ui.Modifier.padding(18.dp)) { KhatmaBook(quran, app.session) } }
        compose.onNodeWithText("تمت الختمة").assertIsDisplayed(); compose.onNodeWithContentDescription("الصفحة 604").performClick(); compose.waitForIdle()
        assertEquals(603, app.session.confirmedPages); compose.onNodeWithContentDescription("الصفحة 604").assertExists()
    }

    /** On the shelf and in the khatma a page is never cut or left out. */
    @Test fun everySmallPageIsWhole() {
        val pages = smallPages(quran, MushafInk(WaqarFonts.mushafFace()))
        for (page in 1..604) {
            val sheet = pages.sheet(page)
            assertEquals("page $page", 1, sheet.screens.size)
            assertEquals("page $page", quran.page(page).joinToString(" ") { it.uthmani }, sheet.screens.single().pieces.joinToString(" ") { it.text })
        }
    }

    @Test fun menuAtNight() = shot("quran-menu-olive", Look.OLIVE) { QuranScreen() }
    @Test fun menuInCharcoal() = shot("quran-menu-charcoal", Look.CHARCOAL) { QuranScreen() }
    @Test fun readerAtNight() = shot("quran-reader-night", Look.CHARCOAL) { ReaderScreen(42, VerseKey(2, 255), isTabHome = true) }
    @Test fun readerInOlive() = shot("quran-reader-olive", Look.OLIVE) { ReaderScreen(42, VerseKey(2, 255), isTabHome = true) }
    @Test fun readerByDay() = shot("quran-reader-light", Look.LIGHT) { ReaderScreen(42, VerseKey(2, 255), isTabHome = true) }

    /** D256: on a dark page the slider still opens, and the menu with the two mushafs (D253). */
    private fun toolsOpen(name: String, look: Look) {
        shot("quran-reader-$name-tools", look) { ReaderScreen(42, VerseKey(2, 255), isTabHome = false) }
        compose.onNodeWithContentDescription("الصفحة 42، ${quran.surah(2)!!.title}").performClick()
        again("quran-reader-$name-slider")
        compose.onNodeWithContentDescription("الانتقال إلى صفحة").assertIsDisplayed()
        compose.onNodeWithContentDescription("أدوات أخرى").performClick()
        compose.waitForIdle()
        compose.onNodeWithText("مصحف المدينة").assertIsDisplayed(); compose.onNodeWithText("بحث").assertIsDisplayed()
        compose.onAllNodes(isRoot())[1].captureRoboImage("build/shots/quran-reader-$name-menu.png")
    }

    @Test fun theToolsOpenInCharcoal() = toolsOpen("charcoal", Look.CHARCOAL)
    @Test fun theToolsOpenInOlive() = toolsOpen("olive", Look.OLIVE)

    /** D256: by day the reader is the cream page exactly as it was; each dark look has its own page, with light ink. */
    @Test fun theReadersColoursFollowTheLook() {
        fun rgb(value: Long) = Color(0xFF000000 or value)
        assertEquals(ReaderInk.Paper, ReaderInk.of(Look.LIGHT)); assertEquals(ReaderInk.Charcoal, ReaderInk.of(Look.CHARCOAL)); assertEquals(ReaderInk.Olive, ReaderInk.of(Look.OLIVE))
        assertEquals(
            ReaderInk(
                page = rgb(0xFBF6E9), ink = rgb(0x1C2924), mark = rgb(0x9A6F26), plaque = rgb(0xF3EAD0), plaqueInk = rgb(0x254D32), gold = rgb(0xB5873F),
                accent = rgb(0x254D32), title = rgb(0x25372B), muted = rgb(0x6B6459), pillInk = rgb(0x4E4637), card = rgb(0xFFFAF3), track = rgb(0xEFE6D3),
                edge = rgb(0xE3D2A6), highlight = rgb(0xC4923A).copy(alpha = 0.27f), onGold = Color.White, toast = rgb(0x1C2924), onToast = rgb(0xFAF6EC),
            ),
            ReaderInk.Paper,
        )
        assertEquals(
            ReaderInk(
                page = rgb(0x121110), ink = rgb(0xEEE8DF), mark = rgb(0xD9B56E), plaque = rgb(0x24211D), plaqueInk = rgb(0xE3C995), gold = rgb(0xD9B56E),
                accent = rgb(0xD9B56E), title = rgb(0xEEE8DF), muted = rgb(0xABA294), pillInk = rgb(0xEEE8DF), card = rgb(0x1C1A17), track = rgb(0x2B2722),
                edge = rgb(0x494237), highlight = rgb(0xD9B56E).copy(alpha = 0.2f), onGold = rgb(0x1A1407), toast = rgb(0x2B2722), onToast = rgb(0xEEE8DF),
            ),
            ReaderInk.Charcoal,
        )
        assertEquals(
            ReaderInk(
                page = rgb(0x1C2620), ink = rgb(0xF1EBDD), mark = rgb(0xD9B56E), plaque = rgb(0x29332B), plaqueInk = rgb(0xE3C995), gold = rgb(0xD9B56E),
                accent = rgb(0xD9B56E), title = rgb(0xF1EBDD), muted = rgb(0xB3AE9C), pillInk = rgb(0xF1EBDD), card = rgb(0x252F28), track = rgb(0x2E382F),
                edge = rgb(0x3F4A3A), highlight = rgb(0xD9B56E).copy(alpha = 0.2f), onGold = rgb(0x1C2620), toast = rgb(0x2E382F), onToast = rgb(0xF1EBDD),
            ),
            ReaderInk.Olive,
        )
        // The small pages on the shelf, on Home and in the khatma are drawn with the default, which is the cream page.
        assertEquals(rgb(0xFBF6E9), ReaderInk.Paper.page)
        for (dark in listOf(ReaderInk.Charcoal, ReaderInk.Olive)) assertTrue("light ink on a dark page", dark.ink.luminance() > 0.7f && dark.page.luminance() < 0.05f)
    }

    @Test fun largePhoneText() {
        var screen by mutableIntStateOf(0)
        shot("quran-huge-menu") {
            CompositionLocalProvider(LocalDensity provides Density(LocalDensity.current.density, 2f)) {
                when (screen) { 0 -> QuranScreen(); 1 -> ReaderScreen(604, null, false); 2 -> KhatmaBook(quran, app.session); else -> QuranSearchScreen() }
            }
        }
        screen = 1; again("quran-huge-reader"); tapVerse(quran.page(604).first().key); again("quran-huge-reader-actions")
        screen = 2; again("quran-huge-khatma")
        screen = 3; again("quran-huge-search")
    }

    @Test fun theSliderAndTheSizesOpen() {
        adjustable()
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
        shot("quran-index") { QuranFinder(quran, startsTyping = false) { router.push(it) } }
        compose.onNodeWithText("البقرة").performClick()
        assertEquals(Screen.Reader(2, VerseKey(2, 1)), router.stack(router.tab).last())
        compose.onNodeWithText("الأجزاء").performClick()
        again("quran-index-juz")
        compose.onNodeWithText("الجزء 2").performClick()
        assertEquals(Screen.Reader(22, VerseKey(2, 142)), router.stack(router.tab).last())
    }

    @Test fun indexAtNight() = shot("quran-index-charcoal", Look.CHARCOAL) { QuranFinder(quran, startsTyping = false) {} }
    @Test fun indexInOlive() = shot("quran-index-olive", Look.OLIVE) { QuranFinder(quran, startsTyping = false) {} }

    @Test fun search() {
        shot("quran-search") { QuranSearchScreen() }
        val field = compose.onNode(hasSetTextAction())
        // A surah however it is typed, a page by its number, and the verses with the words.
        for (typed in listOf("الاسراء", "الإسراء", "سورة الإسراء")) { field.performTextClearance(); field.performTextInput(typed); compose.onNode(hasText("111", substring = true) and hasText("الإسراء")).assertIsDisplayed() }
        field.performTextClearance(); field.performTextInput("281"); compose.onNodeWithText("الصفحة 281").performClick()
        assertEquals(281, (router.stack(router.tab).last() as Screen.Reader).page)
        field.performTextClearance(); field.performTextInput("605"); compose.onNodeWithText("لا توجد نتائج مطابقة.").assertIsDisplayed()
        field.performTextClearance(); field.performTextInput("الله لا اله الا هو الحي القيوم")
        again("quran-search-results")
        compose.onNodeWithText("النتائج: 2").assertIsDisplayed()
        compose.onNodeWithText("الآية 255", substring = true).performClick()
        assertEquals(Screen.Reader(42, VerseKey(2, 255)), router.stack(router.tab).last())
        field.performTextInput("zz")
        compose.onNodeWithText("لا توجد نتائج مطابقة.").assertIsDisplayed()
        again("quran-search-none")
        compose.onNodeWithContentDescription("مسح البحث").performClick(); compose.onNodeWithText("الفاتحة").assertIsDisplayed()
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
        val shown = shown()
        assertTrue("page $number", shown.isNotEmpty() && quran.page(number).joinToString("، ") { it.imlaei }.split("، ").containsAll(shown))
    }

    /** The verses on the screen, as they are spoken. */
    private fun shown() = compose.onAllNodes(isParagraph).fetchSemanticsNodes().flatMap { it.config[SemanticsProperties.ContentDescription].single().split("، ") }

    /** All of the page is on the one screen. */
    private fun assertWholePage(number: Int) {
        assertPage(number)
        assertEquals("page $number is whole", spoken(quran.page(number).map { it.key }), shown())
    }

    /** What a screen with these verses says. */
    private fun spoken(keys: List<VerseKey>) = keys.joinToString("، ") { quran.verse(it)!!.imlaei }.split("، ")

    /** The tests of the sizes read the mushaf that has them (D253). */
    private fun adjustable() { app.prefs.readerMushaf.value = ReaderMushaf.ADJUSTABLE.key }

    private val isChosen = SemanticsMatcher.expectValue(SemanticsProperties.StateDescription, "محدد")

    private fun openTools() { compose.onNodeWithContentDescription("أدوات أخرى").performClick(); compose.waitForIdle() }

    private fun chooseMushaf(title: String) { openTools(); compose.onNodeWithText(title).performClick(); compose.waitForIdle() }

    private fun drag(from: Float, to: Float) {
        compose.onRoot().performTouchInput { swipe(Offset(width * from, height * 0.4f), Offset(width * to, height * 0.42f), 250) }
        compose.waitForIdle()
    }

    private fun pages(width: Float, height: Float, scale: Float) = MushafPages(quran, MushafInk(WaqarFonts.mushafFace()), width, height, scale)

    /** The pages as the reader lays them out on this screen: between the status bar and the tabs. */
    private fun pages(): MushafPages {
        val edge = compose.onAllNodesWithContentDescription("الصفحة التالية").fetchSemanticsNodes().firstOrNull() ?: compose.onNodeWithContentDescription("الصفحة السابقة").fetchSemanticsNode()
        top = edge.positionInRoot.y
        return with(compose.density) { pages(compose.onRoot().fetchSemanticsNode().size.width.toDp().value, edge.size.height.toDp().value, ReaderMushaf.of(app.prefs.readerMushaf.value).scale(app.prefs.readerFontScale.value.toFloat(), 1f)) }
    }
    private var top = 0f
    private fun screen(leaf: Leaf) = pages().screen(leaf)

    /** The top and the bottom of a verse on this screen, in pixels. */
    private fun verseBox(key: VerseKey): Pair<Float, Float> {
        val pages = pages()
        val screen = pages.sheet(quran.verse(key)!!.page).screens.first { key in it.keys }
        val boxes = screen.boxes(key, screen.pitch)
        return with(compose.density) { top + (MushafPages.BAND + boxes.first().top).dp.toPx() to top + (MushafPages.BAND + boxes.last().bottom).dp.toPx() }
    }

    private fun tapVerse(key: VerseKey, long: Boolean = false) {
        val pages = pages()
        val screen = pages.sheet(quran.verse(key)!!.page).screens.first { key in it.keys }
        // In the middle of one of its words that is neither under the controls nor in the 44 dp beside the edges.
        val height = with(compose.density) { compose.onRoot().fetchSemanticsNode().size.height.toDp().value }
        val word = screen.pieces.filter { it.key == key && (it.left + it.right) / 2 in 40f..300f }.minBy { kotlin.math.abs(it.middle - height * 0.42f) }
        val point = with(compose.density) { Offset((MushafPages.MARGIN + (word.left + word.right) / 2).dp.toPx(), top + (MushafPages.BAND + word.middle).dp.toPx()) }
        compose.onRoot().performTouchInput { if (long) longClick(point) else { down(point); up() } }
        compose.waitForIdle()
    }

    private fun press(tool: String) { compose.onNodeWithContentDescription(tool).performClick(); compose.mainClock.advanceTimeByFrame() }

    /** Lets the controls go after the time they show themselves. */
    private fun readAlone() { compose.mainClock.advanceTimeBy(3500); compose.waitForIdle() }

    private fun showControls() {
        readAlone()
        compose.onNode(hasClickAction() and SemanticsMatcher("the page's head") { it.config.getOrNull(SemanticsProperties.ContentDescription)?.any { text -> text.startsWith("الصفحة ") && "سُورَةُ" in text } == true }).performClick()
        compose.waitForIdle()
    }

    private val isParagraph = SemanticsMatcher("the verses of the page") {
        it.config.getOrNull(SemanticsProperties.StateDescription)?.contains("، الآيات ") == true
    }
}
