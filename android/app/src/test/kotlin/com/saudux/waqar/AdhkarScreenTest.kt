package com.saudux.waqar

import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.isRoot
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeUp
import androidx.compose.ui.unit.Density
import com.github.takahirom.roborazzi.captureRoboImage
import com.saudux.waqar.core.AdhkarPeriod
import com.saudux.waqar.core.AdhkarSection
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.TimedAdhkar
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.WaqarRoot
import com.saudux.waqar.ui.adhkar.AdhkarScreen
import com.saudux.waqar.ui.adhkar.AdhkarState
import com.saudux.waqar.ui.adhkar.CounterLayout
import com.saudux.waqar.ui.adhkar.DhikrTextSize
import com.saudux.waqar.ui.adhkar.passageText
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AdhkarScreenTest : Shots() {
    private val morning by lazy { app.library.adhkar.released(AdhkarSection.MORNING, true) }
    private val counter: SemanticsNodeInteraction
        get() = compose.onNode(hasClickAction() and SemanticsMatcher("counter") { node ->
            node.config.getOrNull(SemanticsProperties.ContentDescription)?.any { it.startsWith("عدّاد") } == true
        })

    private fun value() = counter.fetchSemanticsNode().config[SemanticsProperties.StateDescription]
    private fun show(text: String) = compose.onNodeWithText(text).performClick().also { compose.waitForIdle() }
    private fun position(page: Int, of: Int) = compose.onNodeWithContentDescription("الذكر رقم $page من $of").assertIsDisplayed()
    private fun openMenu() = compose.onNodeWithContentDescription("القسم: ", substring = true).performClick().also { compose.waitForIdle() }
    private fun choose(section: AdhkarSection) {
        openMenu()
        compose.onNodeWithText(section.title).performClick()
        compose.waitForIdle()
    }

    @Test fun morningCountsOnceForEachTapAndMovesOnByItself() {
        shot("adhkar-morning") { AdhkarScreen() }
        val first = morning.first()
        assertEquals("0 من ${first.repeatCount}", value())
        assertEquals(first.id, router.adhkarShareItem!!.id)
        repeat(first.repeatCount) { counter.performClick() }
        assertEquals(first.repeatCount, app.session.adhkarCount(first.id, AdhkarPeriod.MORNING))
        compose.mainClock.advanceTimeBy(1_200)
        position(2, morning.size)
        again("adhkar-morning-second")
        show("السابق")
        position(1, morning.size)
        again("adhkar-morning-done")
        counter.performClick() // a finished dhikr moves on and is not counted again
        compose.waitForIdle()
        position(2, morning.size)
        assertEquals(first.repeatCount, app.session.adhkarCount(first.id, AdhkarPeriod.MORNING))
    }

    @Test fun swipeShowsTheNextDhikrAndTheMenuResumesEachSection() {
        shot("adhkar-charcoal", Look.CHARCOAL) { AdhkarScreen() }
        position(1, morning.size)
        compose.onRoot().performTouchInput { swipeUp(startY = centerY, endY = centerY - 300, durationMillis = 200) }
        compose.waitForIdle()
        position(2, morning.size)
        show("التالي")
        position(3, morning.size)
        openMenu()
        compose.onAllNodes(isRoot())[1].captureRoboImage("build/shots/adhkar-menu.png")
        compose.onNodeWithText(AdhkarSection.VARIOUS.title).performClick()
        compose.waitForIdle()
        val various = app.library.adhkar.released(AdhkarSection.VARIOUS, true)
        position(1, various.size)
        again("adhkar-various-charcoal")
        counter.performClick()
        compose.mainClock.advanceTimeBy(1_200)
        choose(AdhkarSection.MORNING)
        position(3, morning.size)
        choose(AdhkarSection.VARIOUS)
        position(2, various.size)
    }

    @Test fun afterPrayerFollowsTheTimetableUntilAPrayerIsChosen() {
        router.adhkarSection = TimedAdhkar.AFTER_PRAYER
        shot("adhkar-after-prayer") { AdhkarScreen() }
        assertNull("asked for once", router.adhkarSection)
        val automatic = Prayer.entries.first { compose.onAllNodesWithText("أذكار آخر صلاة دخل وقتها: ${it.arabicName}").fetchSemanticsNodes().size == 1 }
        val other = if (automatic == Prayer.FAJR) Prayer.DHUHR else Prayer.FAJR
        show(other.arabicName)
        compose.onNodeWithText("اخترت أذكار ما بعد صلاة ${other.arabicName}").assertIsDisplayed()
        // H66: the shared words follow the step on screen.
        assertEquals("أستغفر الله", router.adhkarShareItem!!.text)
        repeat(3) { counter.performClick() }
        compose.waitForIdle()
        assertEquals("3 من 4", value())
        assertTrue(router.adhkarShareItem!!.text.startsWith("اللهم أنت السلام"))
        again("adhkar-after-prayer-chosen")
        // Each prayer has its own counts.
        show("العودة للاختيار التلقائي")
        assertEquals("0 من 4", value())
    }

    @Test fun withoutAPlaceThePrayerIsAskedFor() {
        app.session.useCurrentLocation()
        router.adhkarSection = TimedAdhkar.AFTER_PRAYER
        shot("adhkar-no-place") { AdhkarScreen() }
        compose.onNodeWithText("بعد أي صلاة؟").assertIsDisplayed()
        assertNull(router.adhkarShareItem)
        show(Prayer.MAGHRIB.arabicName)
        assertEquals("0 من 4", value())
    }

    @Test fun longDhikrShowsInFullAndScrollsOnlyWhenEnlarged() {
        shot("adhkar-long-fitted") { AdhkarScreen() }
        val verse = QuranStore.displayText(app.library.quran!!.verse(VerseKey(2, 255))!!.uthmani)
        compose.onNodeWithText(verse).assertIsDisplayed()
        app.prefs.adhkarTextSize.value = "3"
        again("adhkar-long-largest")
        compose.onRoot().performTouchInput { swipeUp(startY = centerY, endY = centerY - 250, durationMillis = 600) }
        compose.waitForIdle()
        position(1, morning.size) // it scrolled inside the page
        again("adhkar-long-scrolled")
        app.prefs.adhkarTextSize.value = ""
        choose(AdhkarSection.SLEEP_AND_WAKING)
        val sleep = app.library.adhkar.released(AdhkarSection.SLEEP_AND_WAKING, true)
        repeat(sleep.indexOfFirst { it.id == "SLEEP_H99" }) { show("التالي") }
        again("adhkar-sleep-h99")
    }

    @Test fun closingPageHasTheDaysBoardAndTheNextList() {
        // Everything in the morning is counted except its last dhikr.
        morning.dropLast(1).forEach { item -> repeat(item.repeatCount) { app.session.incrementAdhkar(item.id, AdhkarPeriod.MORNING, item.repeatCount) } }
        shot("adhkar-progress") { AdhkarScreen() }
        repeat(morning.size) { show("التالي") }
        compose.onNodeWithText("وصلت إلى آخر أذكار الصباح.").assertIsDisplayed()
        assertNull("the closing page has nothing to share", router.adhkarShareItem)
        again("adhkar-closing")
        val last = morning.last()
        repeat(last.repeatCount) { app.session.incrementAdhkar(last.id, AdhkarPeriod.MORNING, last.repeatCount) }
        again("adhkar-closing-complete")
        compose.onNodeWithText("أتممت أذكار الصباح، تقبّل الله منك.").assertIsDisplayed()
        show("تابع: أذكار المساء")
        assertTrue(router.adhkarShareItem != null)
    }

    @Test fun anotherTabKeepsTheSectionItsPlaceAndItsCounts() {
        router.select(WaqarTab.ADHKAR)
        shot("adhkar-root") { WaqarRoot(router) }
        compose.onNodeWithText("شارك هذا الذكر").assertIsDisplayed()
        choose(AdhkarSection.MOSQUE)
        val mosque = app.library.adhkar.released(AdhkarSection.MOSQUE, true)
        show("التالي")
        val before = value()
        counter.performClick()
        compose.mainClock.advanceTimeBy(1_200)
        show("السابق")
        assertTrue(value() != before)
        router.select(WaqarTab.HOME); compose.waitForIdle()
        router.select(WaqarTab.ADHKAR); compose.waitForIdle()
        position(2, mosque.size)
        assertTrue(value() != before)
    }

    @Test fun largePhoneText() {
        shot("adhkar-large-text", Look.OLIVE) {
            CompositionLocalProvider(LocalDensity provides Density(LocalDensity.current.density, 2f)) { AdhkarScreen() }
        }
    }

    @Test fun tiredChoiceIsForTodayOnly() {
        val state = AdhkarState(app)
        val h92 = morning.first { it.id == "MORNING_H92" }
        assertEquals(10, state.target(h92))
        app.prefs.oneWhenTired.value = "2020-01-01|MORNING_H92"
        assertEquals(10, state.target(h92))
        state.chooseOneWhenTired(h92)
        assertEquals("${app.session.todayKey}|MORNING_H92", app.prefs.oneWhenTired.value)
        repeat(3) { state.tap(h92) }
        assertEquals(1, state.count(h92))
    }

    @Test fun textsSizesAndLayoutRules() {
        // A passage from inside a verse starts at its own word.
        val entries = app.library.adhkar.entries.associateBy { it.id }
        fun passage(id: String) = passageText(entries.getValue(id).segments!!.mapNotNull { it.quran }.first(), app.library.quran!!)
        assertTrue(passage("TRAVEL_H207").startsWith("سُبۡحَٰنَ"))
        assertFalse(passage("SICK_QURAN_21_83").startsWith("\u06DE"))
        assertEquals(listOf(null, 112, 125, 145), DhikrTextSize.levels.indices.map(DhikrTextSize::percent))
        assertEquals(listOf(0, 0, 2, 3, 0), listOf("", "x", "2", "9", "-4").map(DhikrTextSize::level))
        assertEquals(206f, CounterLayout.FULL_CLEARANCE); assertEquals(84f, CounterLayout.BAR_CLEARANCE)
        assertFalse(CounterLayout.usesBar(394f, 600f)); assertTrue(CounterLayout.usesBar(395f, 600f))
        // All but after-prayer, which waits for a prayer.
        assertEquals(AdhkarSection.entries - AdhkarSection.AFTER_PRAYER, AdhkarState(app).board)
    }
}
