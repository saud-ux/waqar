package com.saudux.waqar

import android.Manifest
import android.location.LocationManager
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.unit.Density
import com.saudux.waqar.core.AdhkarPeriod
import com.saudux.waqar.core.AdhkarSection
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.CalcMethod
import com.saudux.waqar.core.CalcSettings
import com.saudux.waqar.core.DailyContent
import com.saudux.waqar.core.HijriCalendar
import com.saudux.waqar.core.PlaceSource
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.PrayerDay
import com.saudux.waqar.core.PrayerMoment
import com.saudux.waqar.core.Ramadan
import com.saudux.waqar.core.ResolvedPlace
import com.saudux.waqar.core.ShareKind
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.data.PlaceStatus
import com.saudux.waqar.data.Prefs
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.data.encode
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.home.Home
import com.saudux.waqar.ui.home.SkyPhase
import com.saudux.waqar.ui.home.shortRelative
import com.saudux.waqar.ui.prayer.PrayerTimes
import com.saudux.waqar.ui.prayer.currentPrayer
import com.saudux.waqar.ui.prayer.prayerEmptyMessage
import java.time.Instant
import java.time.LocalDate
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

class HomeTest : Shots() {
    /** A plain Saturday, outside Ramadan. */
    private val date = LocalDate.of(2026, 12, 19)
    private val session get() = app.session
    private fun days(from: LocalDate = date): List<PrayerDay> = (0L..2L).map { session.prayerDay(from.plusDays(it))!! }
    private fun time(prayer: Prayer, minutes: Long = 0): Instant = days().first().time(prayer).plusSeconds(minutes * 60)

    private fun home(name: String, at: Instant, look: Look = Look.LIGHT, days: List<PrayerDay> = days(), textSize: Float = 1f, session: WaqarSession = this.session) =
        shot(name, look) { Scaled(textSize) { Home(session, days) { at } } }

    private fun times(name: String, at: Instant, look: Look = Look.LIGHT, textSize: Float = 1f) =
        shot(name, look) { Scaled(textSize) { PrayerTimes(session, days()) { at } } }

    @Composable private fun Scaled(size: Float, content: @Composable () -> Unit) =
        CompositionLocalProvider(LocalDensity provides Density(LocalDensity.current.density, size), content)

    /** A second session over the same saved settings, as after a restart. */
    private fun restarted(place: ResolvedPlace?, calculation: CalcSettings = CalcSettings()): WaqarSession {
        val prefs = Prefs(app)
        prefs.locationMode.value = "automatic"
        if (place == null) prefs.lastPlace.value = "" else prefs.lastPlace.encode(ResolvedPlace.serializer(), place)
        prefs.calculation.encode(CalcSettings.serializer(), calculation)
        return WaqarSession(app, prefs, app.library).also { await { it.load() } }
    }

    private fun place(latitude: Double, longitude: Double, country: String, city: String, zone: String) = session.place!!.copy(
        latitude = latitude, longitude = longitude, countryCode = country, cityName = city, zoneId = zone,
        source = PlaceSource.entries.first { it != PlaceSource.MANUAL_CITY },
    )

    // Pictures of Home

    @Test fun beforeFajr() = home("home-before-fajr", time(Prayer.FAJR, -95))

    @Test fun day() {
        home("home-day", time(Prayer.DHUHR, 37))
        compose.onNodeWithText("اقرأ في المصحف").performScrollTo()
        again("home-day-end")
    }

    @Test fun sunset() = home("home-sunset", time(Prayer.MAGHRIB, -25), Look.CHARCOAL)

    @Test fun justEntered() = home("home-entered", time(Prayer.MAGHRIB, 7))

    @Test fun afterIsha() {
        home("home-after-isha", time(Prayer.ISHA, 80), Look.OLIVE)
        compose.onNodeWithText("اقرأ في المصحف").performScrollTo()
        again("home-after-isha-end")
    }

    @Test fun ramadanFriday() {
        val friday = generateSequence(LocalDate.of(2027, 2, 1)) { it.plusDays(1) }
            .first { HijriCalendar.today(it.atTime(12, 0).atZone(session.zone).toInstant(), session.zone).month == 9 && it.dayOfWeek.value == 5 }
        val days = days(friday)
        assertNotNull(Ramadan.day(days[0].time(Prayer.ASR), session.zone))
        home("home-ramadan-friday", days[0].time(Prayer.ASR).plusSeconds(3_600), days = days)
    }

    @Test @Config(qualifiers = "ar-rSA-w360dp-h740dp-port-xhdpi")
    fun smallPhoneBiggerText() = home("home-small", time(Prayer.ASR, 45), textSize = 1.3f)

    @Test @Config(qualifiers = "ar-rSA-w390dp-h1900dp-port-xhdpi")
    fun veryLargeText() {
        home("home-large-text", time(Prayer.DHUHR, 37), textSize = 2f)
        compose.onNodeWithContentDescription("المغرب").performClick()
        again("home-large-text-bubble")
    }

    @Test fun noPlace() {
        val fresh = restarted(null)
        home("home-no-place", Instant.now(), days = fresh.days, session = fresh)
        compose.onNodeWithText("حدّد مدينتك", useUnmergedTree = true).assertExists()
        compose.onNodeWithContentDescription("الفجر").assertIsNotEnabled()
        assertEquals("حدّد موقعك أو اختر مدينتك لعرض المواقيت الفعلية.", prayerEmptyMessage(fresh))
    }

    // What Home does

    @Test fun tappingATimeShowsHowFarItIs() {
        home("home-bubble", time(Prayer.DHUHR, 37))
        compose.onNodeWithContentDescription("الظهر، قبل 37 د").assertDoesNotExist()
        compose.onNodeWithContentDescription("الظهر").performClick()
        compose.onNodeWithContentDescription("الظهر، قبل 37 د").assertExists()
        again("home-bubble-passed")
        compose.onNodeWithContentDescription("العشاء").performClick()
        compose.waitForIdle()
        compose.onNodeWithContentDescription("الظهر، قبل 37 د").assertDoesNotExist()
        compose.onNode(hasContentDescription("العشاء، بعد", substring = true)).assertExists()
        again("home-bubble-coming")
        compose.onNodeWithContentDescription("العشاء").performClick()
        compose.waitForIdle()
        compose.onNode(hasContentDescription("العشاء، بعد", substring = true)).assertDoesNotExist()
    }

    @Test fun everythingOnHomeOpensItsPage() {
        router.quranHome = { Screen.Reader(42, isTabHome = true) }
        val at = time(Prayer.DHUHR, 37)
        home("home-taps", at)
        compose.onNodeWithContentDescription("إعدادات الإشعارات").performClick()
        compose.onNodeWithText("الرياض").performClick()
        compose.onNodeWithText("الصلاة القادمة").performClick()
        assertEquals(listOf(Screen.NotificationSettings, Screen.CityPicker, Screen.PrayerTimes), router.stack(WaqarTab.HOME).toList())
        compose.onNodeWithText("القبلة").performClick()
        assertEquals(WaqarTab.QIBLA, router.tab)
        assertTrue("the icon flies from its tile", router.flight!!.frame.width > 0)
        compose.onNodeWithText("متابعة القراءة").performScrollTo().performClick()
        assertEquals(listOf(Screen.Reader(42, isTabHome = true)), router.stack(WaqarTab.QURAN).toList())
        assertNull("cards do not fly", router.flight)
        val verse = DailyContent.verseOfDay(at, session.zone, app.library.quran!!)!!
        compose.onNodeWithText("اقرأ في المصحف").performScrollTo().performClick()
        assertEquals(listOf(Screen.Reader(verse.page, verse.key)), router.stack(WaqarTab.QURAN).toList())
        compose.onNodeWithText("مشاركة").performScrollTo().performClick()
        assertEquals(listOf(Screen.Share(ShareKind.AYAH)), router.stack(WaqarTab.MORE).toList())
    }

    @Test fun progressCountsFinishedAdhkarAndConfirmedPages() {
        val items = app.library.adhkar.released(AdhkarSection.MORNING, verifiedQuran = true)
        val first = items.first()
        repeat(first.repeatCount) { session.incrementAdhkar(first.id, AdhkarPeriod.MORNING, first.repeatCount) }
        (1..151).forEach(session::confirmKhatma)
        home("home-progress", time(Prayer.DHUHR, 37))
        compose.onNode(hasText("1 من ${items.size}")).assertExists()
        compose.onNode(hasContentDescription("ختمة القرآن") and hasStateDescription("25%")).assertExists()
        compose.onNodeWithText("آية اليوم").performScrollTo()
        again("home-progress")
    }

    @Test fun homeGoesBackToItsTopWhenTappedAgain() {
        fun bell() = compose.onNodeWithContentDescription("إعدادات الإشعارات").fetchSemanticsNode().positionInRoot.y
        home("home-top", time(Prayer.DHUHR, 37))
        val atTop = bell()
        compose.onNodeWithText("اقرأ في المصحف").performScrollTo()
        assertTrue(bell() < atTop)
        compose.runOnIdle { router.select(WaqarTab.HOME) }
        compose.waitForIdle()
        assertEquals(atTop, bell())
    }

    @Test fun shortTimesReadAsOnTheIPhone() {
        val now = Instant.parse("2026-12-19T09:00:00Z")
        fun words(minutes: Double) = shortRelative(now, now.plusMillis((minutes * 60_000).toLong()))
        assertEquals(
            listOf("الحين", "بعد 1 د", "قبل 59 د", "بعد ساعة", "قبل ساعتين", "بعد 3 ساعات", "قبل 13 ساعة"),
            listOf(0.4, 0.6, -59.0, 60.0, -100.0, 170.0, -780.0).map(::words),
        )
    }

    @Test fun theSkyFollowsThePrayers() {
        fun phase(prayer: Prayer, minutesLeft: Long) = Instant.EPOCH.let { SkyPhase.of(PrayerMoment(prayer, it.plusSeconds(minutesLeft * 60)), it) }
        assertEquals(SkyPhase.DUSK, SkyPhase.of(null, Instant.EPOCH))
        assertEquals(listOf(SkyPhase.NIGHT, SkyPhase.DAY, SkyPhase.DAY, SkyPhase.SUNSET, SkyPhase.DUSK),
            listOf(phase(Prayer.FAJR, 60), phase(Prayer.ASR, 10), phase(Prayer.MAGHRIB, 61), phase(Prayer.MAGHRIB, 60), phase(Prayer.ISHA, 5)))
    }

    // Prayer times

    @Test fun timesAtDhuhr() {
        times("times-dhuhr", time(Prayer.DHUHR, 37))
        compose.onNode(hasContentDescription("الظهر") and hasStateDescription("${Arabic.time(time(Prayer.DHUHR), session.zone)}، وقتها الآن، السنّة قبلها 4 ركعات، السنّة بعدها ركعتان")).assertExists()
        compose.onNodeWithContentDescription("المغرب").performClick()
        again("times-dhuhr-maghrib")
        compose.onNodeWithContentDescription("العصر").performClick()
        again("times-dhuhr-asr")
    }

    @Test fun timesAfterIsha() = times("times-isha", time(Prayer.ISHA, 80), Look.OLIVE)

    @Test fun timesAfterSunrise() = times("times-sunrise", days().first().sunrise!!.plusSeconds(60), Look.CHARCOAL)

    @Test fun timesWithLargeText() = times("times-large-text", time(Prayer.ASR, 5), textSize = 2f)

    @Test @Config(qualifiers = "ar-rSA-w360dp-h740dp-port-xhdpi")
    fun timesOnASmallPhone() = times("times-small", time(Prayer.DHUHR, 37), textSize = 1.3f)

    @Test fun fajrEndsAtSunrise() {
        val today = days().first()
        assertEquals(Prayer.FAJR, currentPrayer(days(), today, today.sunrise!!.minusSeconds(1)))
        assertNull(currentPrayer(days(), today, today.sunrise!!))
        assertEquals(Prayer.DHUHR, currentPrayer(days(), today, today.time(Prayer.DHUHR)))
    }

    // When there are no times

    @Test fun refusedLocationSaysWhyAndLeadsToThePlacePage() {
        session.useCurrentLocation()
        assertTrue(session.placeStatus is PlaceStatus.Unavailable)
        shot("times-no-place") { PrayerTimes(session, session.days, Instant::now) }
        compose.onNodeWithText((session.placeStatus as PlaceStatus.Unavailable).explanation).assertExists()
        compose.onNodeWithText("حدّد موقعك أو مدينتك").performClick()
        assertEquals(listOf<Screen>(Screen.PrayerLocation), router.stack(WaqarTab.HOME).toList())
    }

    @Test fun locatingSaysSo() {
        shadowOf(app).grantPermissions(Manifest.permission.ACCESS_COARSE_LOCATION)
        shadowOf(app.getSystemService(LocationManager::class.java)).setProviderEnabled(LocationManager.NETWORK_PROVIDER, true)
        session.useCurrentLocation()
        assertEquals(PlaceStatus.Locating, session.placeStatus)
        assertEquals("جارٍ تحديد موقعك…", prayerEmptyMessage(session))
    }

    @Test fun aCountryWithoutADefaultMethodAsksForOne() {
        val cairo = restarted(place(30.04, 31.24, "EG", "القاهرة", "Africa/Cairo"))
        assertEquals(PlaceStatus.LastKnown, cairo.placeStatus)
        shot("times-choose-method") { PrayerTimes(cairo, cairo.days, Instant::now) }
        compose.onNodeWithText("اختر طريقة الحساب المعتمدة في بلدك من إعدادات الصلاة.").assertExists()
        compose.onNodeWithText("اختر طريقة الحساب").performClick()
        assertEquals(listOf<Screen>(Screen.PrayerAdvanced), router.stack(WaqarTab.HOME).toList())
    }

    @Test fun aLastKnownPlaceStillShowsItsTimes() {
        val jeddah = restarted(place(21.54, 39.17, "SA", "جدة", "Asia/Riyadh"))
        assertEquals(PlaceStatus.LastKnown, jeddah.placeStatus)
        shot("home-last-known") { Home(jeddah, jeddah.days, Instant::now) }
        compose.onNodeWithText("جدة").assertExists()
        assertEquals(3, jeddah.days.size)
    }

    @Test fun noSunMeansNoTimes() {
        // The pole has no sunrise or sunset on any ordinary day of the year.
        val pole = restarted(place(89.0, 15.0, "NO", "القطب", "Arctic/Longyearbyen"), CalcSettings(CalcMethod.MUSLIM_WORLD_LEAGUE))
        assertTrue(pole.calculationUnavailable)
        shot("times-polar") { PrayerTimes(pole, pole.days, Instant::now) }
        compose.onNodeWithText("لا تُحسب مواقيت موثوقة لهذا اليوم في موقعك (الشمس لا تشرق أو لا تغرب).").assertExists()
    }
}
