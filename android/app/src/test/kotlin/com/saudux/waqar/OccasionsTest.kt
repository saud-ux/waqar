package com.saudux.waqar

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipe
import androidx.compose.ui.unit.dp
import com.github.takahirom.roborazzi.captureRoboImage
import com.saudux.waqar.core.CalcMethod
import com.saudux.waqar.core.City
import com.saudux.waqar.core.HijriCalendar
import com.saudux.waqar.core.HijriDay
import com.saudux.waqar.core.Ramadan
import com.saudux.waqar.core.RamadanLog
import com.saudux.waqar.core.UmrahProgress
import com.saudux.waqar.core.UmrahStep
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.calendar.CalendarLeaf
import com.saudux.waqar.ui.calendar.HijriCalendarScreen
import com.saudux.waqar.ui.calendar.dailyDhikr
import com.saudux.waqar.ui.calendar.edges
import com.saudux.waqar.ui.calendar.leavesLeft
import com.saudux.waqar.ui.calendar.relativeDay
import com.saudux.waqar.ui.ramadan.RamadanHomeCard
import com.saudux.waqar.ui.ramadan.RamadanScreen
import com.saudux.waqar.ui.ramadan.clockLine
import com.saudux.waqar.ui.ramadan.countWord
import com.saudux.waqar.ui.ramadan.planStatus
import com.saudux.waqar.ui.ramadan.savedPlan
import com.saudux.waqar.ui.umrah.UmrahScreen
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZoneOffset
import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeTrue
import org.junit.Test
import org.robolectric.annotation.Config

private const val TALL = "ar-rSA-w390dp-h1280dp-port-xhdpi"

/** The calendar leaf, the Hijri calendar, Ramadan and the Umrah. */
class OccasionsTest : Shots() {
    private val today get() = HijriCalendar.today(Instant.now(), app.session.zone)
    private fun says(label: String) = compose.onNodeWithContentDescription(label)

    /** A made-up place on the equator where it is now [hour], so a picture can show the fast or the night. */
    private fun goWhereItIs(hour: Int) {
        val east = (hour - Instant.now().atZone(ZoneOffset.UTC).hour).let { if (it > 12) it - 24 else if (it < -11) it + 24 else it }
        app.session.setCalculationMethod(CalcMethod.UMM_AL_QURA)
        // The "Etc" zones count west of Greenwich as positive.
        app.session.selectCity(City(-1, "مكان للتجربة", "Test", "XX", "", "", "", "", 0.0, east * 15.0, "Etc/GMT%+d".format(Locale.ROOT, -east), 0))
        assertEquals(3, app.session.days.size)
    }

    // The calendar leaf

    @Composable
    private fun Leaf() = Column(Modifier.verticalScroll(rememberScrollState()).padding(horizontal = 12.dp, vertical = 24.dp)) { CalendarLeaf() }

    @Test fun leafTurnsFlipsAndOpensTheMonth() {
        shot("leaf") { Leaf() }
        says("اليوم التالي").performClick()
        again("leaf-tomorrow")
        val tomorrow = HijriDay(today.date.plusDays(1))
        says(tomorrow.fullText).assertIsDisplayed()
        says("عودة لليوم").performClick()
        says(today.fullText).assertIsDisplayed()

        // Right is the next day, left the one before; a short or an upright drag turns nothing.
        fun drag(from: String, dx: Float, dy: Float) = says(from).performTouchInput { swipe(center, center + Offset(dx, dy), 200) }
        drag(today.fullText, 260f, 10f); says(tomorrow.fullText).assertIsDisplayed()
        drag(tomorrow.fullText, -260f, 10f); says(today.fullText).assertIsDisplayed()
        drag(today.fullText, 60f, 0f); says(today.fullText).assertIsDisplayed()

        says("اقلب الورقة لذكر اليوم").performClick()
        again("leaf-back")
        compose.onNodeWithText("ذكر اليوم").assertIsDisplayed()
        assertTrue("the back opens nothing", router.stack(router.tab).isEmpty())
        says("اعرض التاريخ").performClick()
        says(today.fullText).performClick()
        assertEquals(listOf<Screen>(Screen.HijriCalendar), router.stack(router.tab).toList())
    }

    @Test fun leafMidRollByDay() = midRoll("leaf", Look.LIGHT)
    @Test fun leafMidRollByNight() = midRoll("leaf-night", Look.CHARCOAL)

    private fun midRoll(name: String, look: Look) {
        shot(name, look) { Leaf() }
        compose.mainClock.autoAdvance = false
        says("اليوم التالي").performClick()
        repeat(2) { compose.mainClock.advanceTimeByFrame() }
        compose.mainClock.advanceTimeBy(110)
        again("$name-rolling")
        compose.mainClock.autoAdvance = true
        compose.waitForIdle()
        says("اقلب الورقة لذكر اليوم").performClick()
        compose.waitForIdle()
        compose.mainClock.autoAdvance = false
        says("اعرض التاريخ").performClick()
        repeat(2) { compose.mainClock.advanceTimeByFrame() }
        compose.mainClock.advanceTimeBy(110)
        again("$name-flipping")
    }

    @Test fun leafOnTheThirteenthAndAnOccasion() {
        shot("leaf-white-day") { Leaf() }
        var day = today
        while (!day.isWhiteDay) { says("اليوم التالي").performClick(); day = HijriDay(day.date.plusDays(1)) }
        again("leaf-white-day")
        while (day.occasion == null) { says("اليوم التالي").performClick(); day = HijriDay(day.date.plusDays(1)) }
        again("leaf-occasion")
    }

    @Test fun withoutAPlaceNothingIsMadeUp() {
        app.session.useCurrentLocation()
        assertTrue(app.session.days.isEmpty())
        shot("leaf-no-place") { Column { Leaf(); RamadanHomeCard(previewDay = 3) } }
        compose.onNodeWithText("حدّد موقعك لعدّاد الإفطار", useUnmergedTree = true).assertIsDisplayed()
    }

    @Test @Config(fontScale = 1.6f) fun leafWithLargeText() = shot("leaf-large-text") { Leaf() }

    @Test fun leafWords() {
        assertEquals(listOf(0, 1, 1, 2, 2), listOf(0, 1, 3, 4, 29).map(::edges))
        assertEquals(listOf("آخر ورقة في رجب", "باقي ورقة واحدة في رجب", "باقي ورقتان في رجب", "باقي 3 أوراق في رجب", "باقي 11 ورقة في رجب"),
            listOf(0, 1, 2, 3, 11).map { leavesLeft(it, "رجب") })
        assertEquals(listOf("أمس", "قبل يومين", "قبل 10 أيام", "قبل 11 يومًا", "اليوم", "غدًا"), listOf(-1, -2, -10, -11, 0, 1).map(::relativeDay))
        // Eight different adhkar in turn, each one of the source's own texts.
        val start = LocalDate.of(2026, 11, 3)
        val texts = (0L..8L).map { dailyDhikr(HijriDay(start.plusDays(it)), ZoneId.of("Asia/Riyadh"), app.library.adhkar)!! }
        assertEquals(8, texts.toSet().size); assertEquals(texts.first(), texts.last())
        val published = app.library.adhkar.entries.map { item -> item.segments.orEmpty().mapNotNull { it.text }.joinToString("").trim() }
        assertTrue(published.containsAll(texts))
        // Riyadh's 3 November 2026 starts at 21:00 UTC the day before: day 9,436 of Apple's count, the fifth text.
        val fifth = app.library.adhkar.entries.first { it.id == "MORNING_H87" }.segments!!.mapNotNull { it.text }.joinToString("").trim()
        assertEquals(fifth, texts.first())
    }

    // The Hijri calendar

    @Test @Config(qualifiers = TALL) fun calendarChoosesDaysAndMonths() {
        shot("calendar") { HijriCalendarScreen() }
        val month = HijriCalendar.month(today.date)
        val white = month.days.first { it.day == 14 }
        says(white.fullText).performClick()
        again("calendar-chosen")
        compose.onNodeWithText(white.gregorianText, useUnmergedTree = true).assertIsDisplayed()
        says("الشهر التالي").performClick()
        compose.onNodeWithText(HijriCalendar.month(today.date, 1).title).assertIsDisplayed()
        compose.onNodeWithText(today.gregorianText, useUnmergedTree = true).assertIsDisplayed()
        says("الشهر السابق").performClick()
        says("الشهر السابق").performClick()
        compose.onNodeWithText(HijriCalendar.month(today.date, -1).title).assertIsDisplayed()
    }

    @Test @Config(qualifiers = TALL) fun calendarInOlive() = shot("calendar-olive", Look.OLIVE) { HijriCalendarScreen() }

    // Ramadan

    @Test @Config(qualifiers = TALL) fun beforeRamadanCountsTheDaysAndKeepsThePlan() {
        assumeTrue("during Ramadan the page shows the month itself", Ramadan.day(Instant.now(), app.session.zone) == null)
        shot("ramadan-before") { RamadanScreen() }
        says("رمضان ${HijriCalendar.distance(Ramadan.untilRamadan(Instant.now(), app.session.zone).second)}").assertIsDisplayed()
        compose.onNodeWithText("20 صفحة يوميًا").assertIsDisplayed()
        compose.onNodeWithText("ختمتان").performClick()
        compose.onNodeWithText("40 صفحة يوميًا").assertIsDisplayed()
        assertEquals("2", app.prefs.ramadanPlan.value)
    }

    @Test @Config(qualifiers = TALL) fun ramadanBoardSavesTheDay() {
        goWhereItIs(15)
        val year = today.year
        app.prefs.ramadanLog.value = (1..10).fold(RamadanLog()) { log, day -> log.toggleWird(year, day) }.toJson()
        shot("ramadan-fasting") { RamadanScreen(previewDay = 12) }
        compose.onNodeWithText("يبقى على الإفطار").assertIsDisplayed()
        compose.onNodeWithText("متأخر 40 صفحة عن الخطة").assertIsDisplayed()

        val key = app.session.todayKey
        compose.onNodeWithText("صيام اليوم").assertIsOff().performClick().assertIsOn()
        assertEquals(setOf(key), app.session.fastingDays); assertEquals(key, app.prefs.fastingDays.value)
        compose.onNodeWithText("صلاة التراويح").performClick().assertIsOn()
        compose.onNodeWithText("ورد اليوم من القرآن").performClick().assertIsOn()
        compose.onNodeWithText("متأخر 20 صفحة عن الخطة").assertIsDisplayed()
        val log = RamadanLog.parse(app.prefs.ramadanLog.value)
        assertTrue(log.prayedTarawih(year, 12)); assertTrue(log.finishedWird(year, 12)); assertEquals(11, log.wirdDays(year))
        compose.onNodeWithText("ثلاث").performScrollTo().performClick()
        again("ramadan-fasting-done")
        assertEquals("the plan never touches the log", log, RamadanLog.parse(app.prefs.ramadanLog.value))

        compose.onNodeWithText("صيام اليوم").performScrollTo().performClick().assertIsOff()
        compose.onNodeWithText("صلاة التراويح").performClick().assertIsOff()
        assertTrue(app.session.fastingDays.isEmpty())
        assertFalse(RamadanLog.parse(app.prefs.ramadanLog.value).prayedTarawih(year, 12))
        // Three khatmas, day 12: 11 days of 60.4 pages are 664, so the wird starts on page 61.
        says("ابدأ ورد اليوم من الصفحة 61").performScrollTo().performClick()
        assertEquals(listOf<Screen>(Screen.Reader(61)), router.stack(router.tab).toList())
    }

    @Test fun ramadanAtNight() {
        goWhereItIs(21)
        shot("ramadan-night") { RamadanScreen(previewDay = 1) }
        compose.onNodeWithText("يبقى على أذان الفجر (نهاية السحور)").assertIsDisplayed()
        compose.onNodeWithText("دعاء الإفطار", useUnmergedTree = true).performScrollTo()
        again("ramadan-night-scrolled")
    }

    @Test fun homeCardOnlyInRamadan() {
        goWhereItIs(15)
        shot("ramadan-home-card") {
            Column(Modifier.padding(16.dp), Arrangement.spacedBy(12.dp)) { RamadanHomeCard(previewDay = 12); RamadanHomeCard() }
        }
        compose.onNodeWithText("رمضان · اليوم 12").performClick()
        assertEquals(listOf<Screen>(Screen.Ramadan), router.stack(router.tab).toList())
    }

    @Test @Config(fontScale = 1.6f) fun ramadanWithLargeText() {
        goWhereItIs(15)
        shot("ramadan-large-text") { RamadanScreen(previewDay = 12) }
    }

    @Test fun ramadanWordsAndPlan() {
        assertEquals("أنت على الخطة، بارك الله فيك.", planStatus(day = 5, doneDays = 5, finishedToday = true, plan = 1))
        assertEquals("متأخر 20 صفحة عن الخطة", planStatus(5, 4, false, 1))
        assertEquals("متأخر 81 صفحة عن الخطة", planStatus(5, 3, true, 2))
        assertEquals("متقدّم 60 صفحة عن الخطة", planStatus(5, 6, false, 3))
        assertEquals(listOf(1, 1, 3, 1), listOf("", "x", "3", "4").map(::savedPlan))
        assertEquals("4 ساعات · 58 دقيقة · 17 ثانية", clockLine(86_400L * 3 + 4 * 3_600 + 58 * 60 + 17))
        assertEquals(listOf("يوم", "يومان", "أيام", "يومًا", "يومًا", "يوم", "أيام"), listOf(1, 2, 10, 11, 99, 100, 103).map { countWord(it, "يوم", "يومان", "أيام", "يومًا") })
    }

    // Umrah

    private val progress get() = UmrahProgress.parse(app.prefs.umrah.value)
    private fun tapLabel(label: String) = says(label).performClick()

    @Test fun umrahCountsSavesAndStartsAgain() {
        shot("umrah-ihram") { UmrahScreen() }
        compose.onNodeWithText("تراجع").assertIsNotEnabled()
        tapLabel("الإحرام والنية، من الميقات")
        for (round in 1..3) tapLabel("الطواف، الشوط $round من 7، حول الكعبة")
        again("umrah-tawaf")
        assertEquals("1,3,0,0", app.prefs.umrah.value)
        compose.onNodeWithText("تراجع").performClick()
        for (round in 3..7) tapLabel("الطواف، الشوط $round من 7، حول الكعبة")
        again("umrah-tawaf-complete")
        assertEquals(UmrahStep.TAWAF, progress!!.step)
        tapLabel("اكتمل الطواف، 7 أشواط")
        again("umrah-prayer")
        tapLabel("ركعتان خلف المقام، أو في أي مكان من المسجد")
        tapLabel("السعي، الشوط 1 من 7، إلى المروة")
        again("umrah-sai")
        for (round in 2..7) tapLabel("السعي، الشوط $round من 7، ${if (round % 2 == 0) "إلى الصفا" else "إلى المروة"}")
        tapLabel("اكتمل السعي، انتهيت عند المروة")
        tapLabel("الحلق أو التقصير، وبه تتم العمرة")
        again("umrah-finished")
        assertEquals("4,7,7,1", app.prefs.umrah.value)

        // A step marker goes back to it and keeps the rounds; starting again asks first.
        tapLabel("السعي، تمّت")
        assertEquals(UmrahProgress(UmrahStep.SAI, 7, 7), progress)
        tapLabel("بدء من جديد")
        compose.onNode(isDialog()).captureRoboImage("build/shots/umrah-reset.png")
        compose.onNodeWithText("إلغاء").performClick()
        assertEquals(UmrahProgress(UmrahStep.SAI, 7, 7), progress)
        tapLabel("بدء من جديد")
        compose.onNodeWithText("ابدأ من جديد").performClick()
        assertEquals(UmrahProgress(), progress)
        says("الإحرام والنية، من الميقات").assertIsDisplayed()
    }

    @Test fun umrahKeepsTheScreenOnOnlyWhileOpen() {
        app.prefs.umrah.value = "damaged"
        var open by mutableStateOf(true)
        shot("umrah-damaged-record") { if (open) UmrahScreen() }
        says("الإحرام والنية، من الميقات").assertIsDisplayed()
        val view = compose.activity.window.decorView.let { root -> generateSequence(listOf(root)) { level -> level.flatMap { v -> (v as? android.view.ViewGroup)?.let { g -> (0 until g.childCount).map(g::getChildAt) }.orEmpty() }.ifEmpty { null } }.flatten().toList() }
        assertTrue(view.any { it.keepScreenOn })
        open = false
        compose.waitForIdle()
        assertFalse(view.any { it.keepScreenOn })
    }

    @Test @Config(fontScale = 1.6f) fun umrahWithLargeText() {
        app.prefs.umrah.value = UmrahProgress(UmrahStep.PRAYER, 7).stored()
        shot("umrah-prayer-large-text") { UmrahScreen() }
        compose.runOnIdle { app.prefs.umrah.value = UmrahProgress(UmrahStep.SAI, 7, 3).stored() }
        again("umrah-sai-large-text")
    }
}
