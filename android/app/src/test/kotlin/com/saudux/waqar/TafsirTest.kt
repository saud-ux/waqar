package com.saudux.waqar

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.getBoundsInRoot
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipe
import androidx.compose.ui.test.swipeUp
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.Language
import com.saudux.waqar.core.MushafBox
import com.saudux.waqar.core.Tafsir
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.Words
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.WaqarFonts
import com.saudux.waqar.ui.quran.Leaf
import com.saudux.waqar.ui.quran.MushafInk
import com.saudux.waqar.ui.quran.MushafPages
import com.saudux.waqar.ui.quran.ReaderScreen
import com.saudux.waqar.ui.quran.TafsirPlace
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.robolectric.annotation.Config

/** D281: «التفسير» among the verse's circles, and its card. */
class TafsirTest : Shots() {
    private val quran get() = app.library.quran!!
    private val moyassar get() = app.texts.tafsir(Tafsir.MOYASSAR)!!

    @After fun backToArabic() { Words.use(Language.ARABIC) }

    @Test fun alMuyassarIsInTheAppWhole() {
        assertTrue(moyassar.isWhole); assertTrue(moyassar.isRtl)
        val missing = quran.surahs.flatMap { s -> (1..s.ayahCount).map { VerseKey(s.number, it) } }.filter { moyassar.explained(it) == null }
        assertEquals(emptyList<VerseKey>(), missing)
        // The Complex explains 3:3 and 3:4 together.
        for (ayah in 3..4) assertEquals(3..4, moyassar.explained(VerseKey(3, ayah))!!.ayahs)
        assertEquals(5..5, moyassar.explained(VerseKey(3, 5))!!.ayahs)
    }

    @Test fun theCardStandsBesideItsVerse() {
        val height = 700f
        fun box(top: Float, bottom: Float) = MushafBox(16f, top, 374f, bottom)
        for ((top, bottom) in listOf(40f to 80f, 40f to 300f, 330f to 370f, 400f to 660f, 620f to 660f)) {
            val place = TafsirPlace.of(box(top, bottom), height)
            assertFalse(place.coversVerse)
            assertTrue(place.most <= height * 0.55f)
            for (card in listOf(120f, place.most + TafsirPlace.POINTER)) {
                val y = place.top(card, height)
                assertTrue("$top $card: $y", y >= 0 && y + card <= height && (y + card <= top + 0.1f || y >= bottom - 0.1f))
            }
        }
        // A verse as long as the page leaves no room at all.
        assertTrue(TafsirPlace.of(box(30f, 670f), height).coversVerse)
    }

    private fun open(page: Int, look: Look = Look.LIGHT, name: String) {
        shot(name, look) { ReaderScreen(page, null, isTabHome = false) }
        compose.mainClock.advanceTimeBy(3500); compose.waitForIdle()
    }

    /** Where a word of the verse is on the screen, in pixels; [side] is 0 at the left edge and 1 at the right one. */
    private fun point(key: VerseKey, side: Float = 0.5f): Offset {
        val area = (compose.onAllNodesWithContentDescription("الصفحة التالية").fetchSemanticsNodes() + compose.onAllNodesWithContentDescription("Next page").fetchSemanticsNodes() + compose.onAllNodesWithContentDescription("الصفحة السابقة").fetchSemanticsNodes()).first()
        return with(compose.density) {
            val pages = MushafPages(quran, MushafInk(WaqarFonts.mushafFace()), compose.onRoot().fetchSemanticsNode().size.width.toDp().value, area.size.height.toDp().value, 1f)
            val screen = pages.screen(Leaf(quran.verse(key)!!.page))
            val word = screen.pieces.filter { it.key == key }.minBy { kotlin.math.abs((it.left + it.right) / 2 - side * 358) }
            val x = (MushafPages.MARGIN + (word.left + word.right) / 2).coerceIn(46f, area.boundsInRoot.right.coerceAtLeast(390f * density).toDp().value.coerceAtMost(344f))
            Offset(x.dp.toPx(), area.positionInRoot.y + (MushafPages.BAND + word.middle).dp.toPx())
        }
    }

    private fun touch(key: VerseKey, side: Float = 0.5f) {
        val at = point(key, side)
        compose.onRoot().performTouchInput { down(at); up() }
        compose.waitForIdle()
    }

    private fun tafsir(key: VerseKey, side: Float = 0.5f) {
        touch(key, side)
        compose.onNodeWithContentDescription("التفسير").performClick()
        waitForText()
    }

    private fun waitForText() { compose.waitUntil(20_000) { compose.onAllNodesWithTag("tafsir.card").fetchSemanticsNodes().isNotEmpty() }; Thread.sleep(700); compose.waitForIdle() }

    @Test fun fiveCirclesWhereverTheVerseIs() {
        val verses = quran.page(50)
        open(50, name = "tafsir-ring")
        val names = listOf("حفظ الموضع", "علامة", "التفسير", "استماع", "نسخ")
        val middle = verses[verses.size / 2].key
        for ((name, key, side) in listOf(Triple("top", verses.first().key, 0.5f), Triple("middle", middle, 0.5f), Triple("bottom", verses.last().key, 0.5f), Triple("left", middle, 0f), Triple("right", middle, 1f))) {
            touch(key, side)
            again("tafsir-ring-$name")
            val boxes = names.map { compose.onNodeWithContentDescription(it).assertIsDisplayed().fetchSemanticsNode().boundsInRoot }
            val width = compose.onRoot().fetchSemanticsNode().size.width
            for (box in boxes) assertTrue("$name $box", box.left >= 0 && box.right <= width && box.width > 100)
            for (one in boxes.indices) for (two in one + 1 until boxes.size) assertTrue("$name", (boxes[one].center - boxes[two].center).getDistance() >= boxes[one].width)
            // From the left, with the tafsir in the middle.
            assertEquals(boxes.sortedBy { it.center.x }, boxes)
            touch(key, side)
        }
        compose.onAllNodesWithTag("tafsir.card").assertCountEquals(0)
    }

    @Test fun theCardAtTheTopTheMiddleAndTheBottom() {
        val verses = quran.page(50)
        open(50, name = "tafsir-page")
        for ((name, verse) in listOf("top" to verses.first(), "middle" to verses[verses.size / 2], "bottom" to verses.last())) {
            tafsir(verse.key)
            again("tafsir-card-$name")
            compose.onNodeWithText("التفسير الميسر · مجمع الملك فهد لطباعة المصحف الشريف").assertIsDisplayed()
            compose.onNodeWithText("الميسر").assertIsSelected()
            compose.onAllNodesWithContentDescription("نسخ").assertCountEquals(0)
            // Beside the card, everything is put away.
            compose.onNodeWithTag("tafsir.card").performSemanticsAction(SemanticsActions.Dismiss)
            compose.onAllNodesWithTag("tafsir.card").assertCountEquals(0)
            compose.onAllNodesWithContentDescription("نسخ").assertCountEquals(0)
        }
    }

    @Test fun twoVersesOfOneTafsirSayWhichTheyAre() {
        open(50, name = "tafsir-span")
        tafsir(VerseKey(3, 3))
        compose.onNodeWithText("الآيتان 3-4").assertIsDisplayed()
        again("tafsir-span")
        // Another verse moves the card to it, without the circles.
        val other = quran.page(50).last().key
        touch(other)
        waitForText()
        compose.onNodeWithTag("tafsir.card").assertIsDisplayed()
        compose.onNodeWithText(moyassar.explained(other)!!.meaning.text).assertExists()
        compose.onAllNodesWithContentDescription("نسخ").assertCountEquals(0)
        compose.runOnUiThread { compose.activity.onBackPressedDispatcher.onBackPressed() }
        compose.waitForIdle()
        compose.onAllNodesWithTag("tafsir.card").assertCountEquals(0)
    }

    @Test fun aLongTafsirScrollsInsideAndNeverTurnsThePage() {
        app.prefs.tafsir.value = "arabic_moyassar"
        val long = (1..604).asSequence().flatMap { quran.page(it) }.filter { it.key.surah > 1 }.maxBy { moyassar.explained(it.key)!!.meaning.text.length }
        open(long.page, Look.CHARCOAL, "tafsir-long")
        tafsir(long.key)
        again("tafsir-long-dark")
        val card = compose.onNodeWithTag("tafsir.card")
        assertTrue(card.getBoundsInRoot().let { it.bottom - it.top } <= 844.dp * 0.56f)
        compose.onNodeWithText("التفسير الميسر · مجمع الملك فهد لطباعة المصحف الشريف").assertIsDisplayed()
        card.performTouchInput { swipeUp() }
        card.performTouchInput { swipe(Offset(width * 0.2f, height * 0.6f), Offset(width * 0.9f, height * 0.6f), 200) }
        compose.waitForIdle()
        card.assertIsDisplayed()
        compose.onNodeWithText("التفسير الميسر · مجمع الملك فهد لطباعة المصحف الشريف").assertIsDisplayed()
        again("tafsir-long-scrolled")
    }

    @Test @Config(fontScale = 1.6f) fun theTextFollowsThePhonesSize() {
        open(50, Look.OLIVE, "tafsir-large")
        tafsir(quran.page(50).last().key)
        again("tafsir-large")
        compose.onNodeWithTag("tafsir.card").assertIsDisplayed()
    }

    @Test @Config(qualifiers = "ar-rSA-w320dp-h568dp-port-xhdpi") fun aNarrowPhone() {
        open(50, name = "tafsir-narrow")
        touch(quran.page(50)[4].key)
        again("tafsir-ring-narrow")
        compose.onNodeWithContentDescription("التفسير").performClick()
        waitForText()
        again("tafsir-narrow")
    }

    @Test fun theOthersAreDownloadedAfterATapAndTheChoiceStays() {
        val verse = quran.page(50).last().key
        val key = "arabic_saadi"
        val data = EncFixture.zip(EncFixture.quran(app, key, "ar", "تفسير السعدي", "شرح"))
        val file = "tafsirs/$key-1.0.json.gz"
        TinyServer(mutableMapOf(file to data, "index.json" to """{"format":1,"made":"","tafsirs":[${EncFixture.entry(key, "ar", "العربية", "Arabic", "rtl", "1.0", file, data)}]}""".toByteArray())).use { server ->
            app.enc.reset(); app.enc.base = server.base; app.enc.allowsNetwork = true
            open(50, name = "tafsir-download")
            tafsir(verse)
            compose.onNodeWithText("السعدي").performClick()
            compose.waitUntil(20_000) { compose.onAllNodesWithText("تنزيل التفسير · ", substring = true).fetchSemanticsNodes().isNotEmpty() }
            again("tafsir-download")
            assertFalse("nothing before the tap", file in server.asked)
            server.cutAt = 90
            compose.onNodeWithText("تنزيل التفسير · ", substring = true).performClick()
            compose.waitUntil(20_000) { compose.onAllNodesWithText("إعادة المحاولة · ", substring = true).fetchSemanticsNodes().isNotEmpty() }
            again("tafsir-download-failed")
            server.cutAt = null
            compose.onNodeWithText("إعادة المحاولة · ", substring = true).performClick()
            compose.waitUntil(20_000) { compose.onAllNodesWithText("شرح ${verse.surah}:${verse.ayah}").fetchSemanticsNodes().isNotEmpty() }
            compose.onNodeWithText("تفسير السعدي · عبد الرحمن بن ناصر السعدي").assertIsDisplayed()
            assertEquals(key, app.prefs.tafsir.value)
            again("tafsir-saadi")
        }
        app.enc.reset()
    }

    @Test fun inAnotherLanguageItsMeaningIsAChoiceToo() {
        app.choose(Language.ENGLISH)
        open(50, name = "en-tafsir")
        val verse = quran.page(50).last().key
        touch(verse)
        Thread.sleep(700); compose.waitForIdle()
        again("en-tafsir-ring")
        compose.onNodeWithText("Meaning ·", substring = true).assertIsDisplayed()
        compose.onNodeWithContentDescription("Tafsir").performClick()
        waitForText()
        compose.onNodeWithText("English").assertIsSelected()
        assertNotNull(app.texts.meanings("english_rwwad"))
        again("en-tafsir-card")
        compose.onNodeWithText("Al-Muyassar").performClick()
        waitForText()
        compose.onNodeWithText("التفسير الميسر · مجمع الملك فهد لطباعة المصحف الشريف").assertIsDisplayed()
        again("en-tafsir-card-arabic")
    }
}
