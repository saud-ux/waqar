package com.saudux.waqar

import android.os.Looper
import android.provider.Settings
import androidx.activity.compose.LocalActivityResultRegistryOwner
import androidx.activity.result.ActivityResultRegistry
import androidx.activity.result.ActivityResultRegistryOwner
import androidx.activity.result.contract.ActivityResultContract
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotSelected
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isSelectable
import androidx.compose.ui.test.isSelected
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipe
import androidx.compose.ui.test.swipeLeft
import androidx.compose.ui.test.swipeRight
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import androidx.core.app.ActivityOptionsCompat
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.AsrMethod
import com.saudux.waqar.core.CalcMethod
import com.saudux.waqar.core.HighLatitude
import com.saudux.waqar.core.PlaceSource
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.ResolvedPlace
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.data.LocationDriver
import com.saudux.waqar.data.PlaceStatus
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.data.encode
import com.saudux.waqar.notify.AdhanSound
import com.saudux.waqar.notify.NoticeChannel
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.prayer.CityPickerScreen
import com.saudux.waqar.ui.prayer.matchRange
import com.saudux.waqar.ui.prayer.FocusGuideScreen
import com.saudux.waqar.ui.prayer.PrayerAdvancedScreen
import com.saudux.waqar.ui.prayer.PrayerLocationScreen
import com.saudux.waqar.ui.prayer.PrayerSoundScreen
import com.saudux.waqar.ui.prayer.TravelCard
import com.saudux.waqar.ui.prayer.locationSky
import java.time.Duration
import java.time.LocalDate
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadows.ShadowMediaPlayer

class PrayerSettingsTest : Shots() {
    private val session get() = app.session
    private val opened get() = shadowOf(app).nextStartedActivity

    /** The map's dot never stops pulsing, so the test moves the clock itself. */
    private fun still() { compose.mainClock.autoAdvance = false }
    private fun later(millis: Long = 1_000) {
        compose.waitForIdle() // what a touch changed reaches the screen first
        compose.mainClock.advanceTimeBy(millis)
    }
    private fun described(text: String) = compose.onNodeWithContentDescription(text)

    // Location

    @Test fun aChosenCity() {
        still()
        shot("prayer-location-city") { PrayerLocationScreen() }
        compose.onNode(hasText("الرياض") and isSelectable()).assertIsSelected()
        compose.onNodeWithText("كل المدن").performScrollTo().performClick()
        assertEquals(Screen.CityPicker, router.stack(WaqarTab.HOME).last())
        described("خلفية فاتحة").performClick()
        later()
        again("prayer-location-city-day")
        assertFalse(app.prefs.settingsNight.value)
        compose.onNode(hasText("مكة المكرمة") and isSelectable()).performClick()
        later(2_000)
        assertEquals("مكة المكرمة", session.manualCity?.displayName)
        compose.onNode(hasText("مكة المكرمة") and isSelectable()).assertIsSelected()
        session.selectCity(session.cities!!.search("أبها").first())
        later(2_000)
        compose.onNode(hasText("أبها") and isSelectable()).assertIsSelected()
        again("prayer-location-abha")
        // A city that has no button of its own gets one, first in the row.
        session.selectCity(session.cities!!.search("نجران").first())
        later(2_000)
        compose.onNode(hasText("نجران") and isSelectable()).assertIsSelected()
        again("prayer-location-najran")
    }

    @Test @Config(qualifiers = "ar-rSA-w360dp-h740dp-port-xhdpi") fun locationOnASmallPhone() {
        shadowOf(app).grantPermissions(LocationDriver.PERMISSION)
        startedAt(ResolvedPlace(26.30, 44.82, "Asia/Riyadh", "SA", "الزلفي", PlaceSource.GEOCODER, 0))
        still()
        app.prefs.settingsNight.value = false
        shot("prayer-location-small") { PrayerLocationScreen() }
        compose.onNodeWithText("حدّث موقعي وأنا مسافر").assertIsDisplayed()
    }

    @Test fun thePlaneTakesOffAndComesBackToLand() {
        still()
        var on by mutableStateOf(false)
        shot("travel-off") {
            Column(Modifier.padding(16.dp), Arrangement.spacedBy(12.dp)) {
                for (night in listOf(false, true)) Box(Modifier.locationSky(night).padding(12.dp)) {
                    TravelCard(on, night, "حدّث موقعي وأنا مسافر", { if (it) "يُحدَّث موقعك عندما تفتح وقار" else "اضغط هنا ليُحدَّث عندما تفتح وقار" }) { on = !on }
                }
            }
        }
        fun tap() { compose.onAllNodesWithText("حدّث موقعي وأنا مسافر")[0].performClick() }
        tap()
        later(650)
        again("travel-taking-off")
        later(3_000)
        compose.onAllNodesWithText("حدّث موقعي وأنا مسافر")[0].assertIsSelected()
        again("travel-on")
        tap()
        later(300)
        again("travel-leaving")
        later(650)
        again("travel-landing")
        later(3_000)
        compose.onAllNodesWithText("حدّث موقعي وأنا مسافر")[0].assertIsNotSelected()
        again("travel-landed")
    }

    @Test fun theSwitchOnlyShowsAndTheRowAsksForPermission() {
        still()
        shot("prayer-location-automatic-unused") { Answering(false) { PrayerLocationScreen() } }
        compose.onNodeWithText("موقعي تلقائيًا").performClick()
        later()
        again("prayer-location-automatic-unused")
        assertFalse("looking is not choosing", session.isAutomatic)
        compose.onNodeWithText("غير مستخدم الآن. فعّله من الأسفل.").assertExists()
        compose.onNodeWithText("فتح إعدادات التطبيق في الجوال").assertDoesNotExist()
        compose.onNodeWithText("حدّث موقعي وأنا مسافر").performScrollTo().performClick()
        later()
        assertTrue(session.isAutomatic); assertNull(session.place); assertTrue(session.placeStatus is PlaceStatus.Unavailable)
        compose.onNodeWithText("فتح إعدادات التطبيق في الجوال").performScrollTo()
        later()
        again("prayer-location-refused")
        compose.onNodeWithText("فتح إعدادات التطبيق في الجوال").performClick()
        assertEquals(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, opened.action)
    }

    @Test fun theAutomaticPlaceOnTheMap() {
        shadowOf(app).grantPermissions(LocationDriver.PERMISSION)
        startedAt(ResolvedPlace(21.49, 39.19, "Asia/Riyadh", "SA", "جدة", PlaceSource.GEOCODER, 0))
        still()
        shot("prayer-location-automatic") { PrayerLocationScreen() }
        compose.onNodeWithText("آخر موقع موثوق محفوظ").assertExists()
        compose.onNodeWithText("جدة").assertExists()
        compose.onNodeWithText("يُحدَّث موقعك عندما تفتح وقار").assertExists()
        compose.onNode(hasText("حدّث موقعي وأنا مسافر") and isSelectable()).assertIsSelected()
    }

    @Test fun aPlaceAbroadHasNoSaudiRegion() {
        startedAt(ResolvedPlace(51.51, -0.13, "Europe/London", "GB", "لندن", PlaceSource.GEOCODER, 0))
        still()
        shot("prayer-location-london") { PrayerLocationScreen() }
        compose.onNodeWithText("لندن").assertExists()
        assertEquals(0, compose.onAllNodesWithText("منطقة", substring = true).fetchSemanticsNodes().size)
    }

    /** The app as it starts with a GPS place saved by an earlier launch. */
    private fun startedAt(place: ResolvedPlace) {
        app.prefs.locationMode.value = "automatic"
        app.prefs.lastPlace.encode(ResolvedPlace.serializer(), place)
        val restored = WaqarSession(app, app.prefs, app.library)
        await { restored.load() }
        restored.readPermissions()
        WaqarApp::class.java.getDeclaredField("session\$delegate").apply { isAccessible = true }.set(app, lazyOf(restored))
    }

    /** Stands for Android's permission question. */
    @Composable
    private fun Answering(answer: Boolean, content: @Composable () -> Unit) {
        val owner = object : ActivityResultRegistryOwner {
            override val activityResultRegistry = object : ActivityResultRegistry() {
                override fun <I, O> onLaunch(requestCode: Int, contract: ActivityResultContract<I, O>, input: I, options: ActivityOptionsCompat?) {
                    dispatchResult(requestCode, answer)
                }
            }
        }
        CompositionLocalProvider(LocalActivityResultRegistryOwner provides owner, content = content)
    }

    // Cities

    @Test fun cityPicker() {
        val field = "ابحث عن مدينة"
        router.push(Screen.PrayerLocation); router.push(Screen.CityPicker)
        shot("prayer-cities") { CityPickerScreen() }
        // D237: the chosen city is marked in the list, and «موقعي الحالي» is not.
        compose.onNode(hasText("الرياض") and isSelectable()).assertIsSelected()
        compose.onNode(hasText("موقعي الحالي") and isSelectable()).assertIsNotSelected()
        compose.onNodeWithText("المدن").assertExists()
        described(field).performTextInput("zzzz")
        again("prayer-cities-none")
        compose.onNodeWithText("لا توجد مدينة بهذا الاسم", substring = true).assertExists()
        described("مسح البحث").performClick()
        described(field).performTextInput("الخالدية")
        again("prayer-cities-search")
        described("مسح البحث").performClick()
        described(field).performTextInput("jeddah")
        compose.onAllNodesWithText("جدة")[0].performClick()
        // The check pops in first; then the sheet goes down and the times change.
        compose.mainClock.advanceTimeBy(1_000)
        compose.waitForIdle()
        assertEquals("جدة", session.city)
        assertEquals(Screen.PrayerLocation, router.stack(WaqarTab.HOME).last())
    }

    /** D237: the typed letters are found in the name with the search's own folding, to be drawn in gold. */
    @Test fun theTypedLettersAreFoundInTheName() {
        assertEquals(0..2, matchRange("جده", "جدة"))
        assertEquals(6..8, matchRange("ابه", "مدينة أبها"))
        assertEquals(0..1, matchRange("ri", "Riyadh"))
        assertNull(matchRange("jeddah", "جدة"))
        assertNull(matchRange("  ", "جدة"))
    }

    @Test fun cityPickerAsksAndGoesBackToAutomatic() {
        router.push(Screen.PrayerLocation); router.push(Screen.CityPicker)
        shot("prayer-cities-charcoal", Look.CHARCOAL) { Answering(false) { CityPickerScreen() } }
        compose.onNode(hasText("موقعي الحالي") and isSelectable()).performClick()
        compose.waitForIdle()
        assertTrue(session.isAutomatic)
        assertEquals(Screen.PrayerLocation, router.stack(WaqarTab.HOME).last())
    }

    // Calculation

    private fun times() = Prayer.entries.map { session.today!!.time(it) }

    @Test fun everyChoiceIsListedAndChangesTheTimes() {
        shot("prayer-advanced") { PrayerAdvancedScreen() }
        compose.onNodeWithText("داخل المملكة تُستخدم أم القرى (مكة المكرمة) تلقائيًا، ويمكنك تغييرها.").assertExists()
        val automatic = times()
        // The iPhone's list, letter by letter (CalculationSettings.swift).
        val methods = listOf("أم القرى (مكة المكرمة)", "رابطة العالم الإسلامي", "الهيئة المصرية العامة للمساحة", "جامعة العلوم الإسلامية بكراتشي",
            "الإمارات (دبي)", "الكويت", "قطر", "سنغافورة وماليزيا وإندونيسيا", "تركيا (تقريب لطريقة ديانت)", "معهد الجيوفيزياء بجامعة طهران",
            "أمريكا الشمالية (ISNA)", "لجنة رؤية الهلال", "وزارة الأوقاف المغربية")
        methods.forEachIndexed { index, name ->
            compose.onNodeWithText("طريقة الحساب").performScrollTo().performClick()
            compose.waitForIdle()
            if (index == 0) {
                compose.onNode(hasText("تلقائي (أم القرى داخل المملكة)") and isSelected()).assertExists()
                again("prayer-advanced-methods")
            }
            compose.onNode(hasText(name) and isSelectable()).performScrollTo().performClick()
            compose.waitForIdle()
            assertEquals(CalcMethod.entries[index], session.calculation.method)
            compose.onNodeWithText("الطريقة المحفوظة: $name.").assertExists()
            if (index == 0) assertEquals(automatic, times()) else assertNotEquals("$name changes the times", automatic, times())
        }
        assertEquals(methods.size, CalcMethod.entries.size)
        session.setCalculationMethod(null)
        assertEquals(automatic, times())

        compose.onNodeWithText("حساب وقت العصر").performScrollTo().performClick()
        compose.onNode(hasText("الجمهور (ظل المثل)") and isSelected()).assertExists()
        again("prayer-advanced-asr")
        compose.onNodeWithText("الحنفي (ظل المثلين)").performClick()
        compose.waitForIdle()
        assertEquals(AsrMethod.HANAFI, session.calculation.asr)
        assertTrue("the Hanafi Asr is later", times()[2] > automatic[2])
    }

    @Test fun highLatitudesAbroad() {
        startedAt(ResolvedPlace(59.33, 18.07, "Europe/Stockholm", "SE", "ستوكهولم", PlaceSource.GEOCODER, 0))
        shot("prayer-advanced-abroad", Look.OLIVE) { PrayerAdvancedScreen() }
        compose.onNodeWithText("خارج المملكة لا يفترض وقار طريقة حساب؛ اختر طريقة معتمدة لبلدك.").assertExists()
        assertNull("no times until a method is chosen", session.today)
        compose.onNodeWithText("طريقة الحساب").performClick()
        compose.onNodeWithText("رابطة العالم الإسلامي — مقترحة لبلدك").performClick()
        compose.waitForIdle()
        assertEquals(CalcMethod.MUSLIM_WORLD_LEAGUE, session.calculation.method)

        val fajr = listOf("تلقائي (حسب خط العرض)", "منتصف الليل", "سُبع الليل", "زاوية الشفق").mapIndexed { index, name ->
            compose.onNodeWithText("خطوط العرض العليا").performScrollTo().performClick()
            compose.waitForIdle()
            if (index == 0) again("prayer-advanced-high-latitude")
            compose.onNode(hasText(name) and isSelectable()).performClick()
            compose.waitForIdle()
            assertEquals(HighLatitude.entries[index], session.calculation.highLatitude)
            // In April the night still has a Fajr, but each rule lets it begin at another moment.
            session.prayerDay(LocalDate.of(2027, 4, 14))!!.time(Prayer.FAJR)
        }
        assertEquals("the three rules give three times", 3, fajr.drop(1).toSet().size)

        session.setCalculationMethod(CalcMethod.MOONSIGHTING_COMMITTEE)
        compose.onNodeWithText("طريقة لجنة رؤية الهلال لها تقديرها الخاص للفجر والعشاء حسب الفصل، فلا يغيّرها هذا الخيار.").performScrollTo()
        compose.onNodeWithText("مواعيد الإقامة").performScrollTo()
        again("prayer-advanced-abroad-end")
        compose.onNodeWithText("مواعيد الإقامة").performClick()
        assertEquals(Screen.IqamaSettings, router.stack(WaqarTab.HOME).last())
    }

    // Sound

    @Test fun swipesChangeThePrayerAndTheSound() {
        still()
        shot("prayer-sound-start") { PrayerSoundScreen() }
        described("الفجر").performClick()
        later(2_000)
        described("وقت الفجر", part = true).assertExists()
        again("prayer-sound-fajr")

        // A swipe from right to left moves on, the other way goes back, and Fajr is the first.
        fun swipePage(left: Boolean) {
            compose.onRoot().performTouchInput {
                val (from, to) = if (left) 0.8f to 0.2f else 0.2f to 0.8f
                swipe(Offset(width * from, height * 0.62f), Offset(width * to, height * 0.62f), 200)
            }
            later(2_000)
        }
        swipePage(left = true)
        again("prayer-sound-swiped")
        described("وقت الظهر", part = true).assertExists()
        swipePage(left = false); swipePage(left = false)
        described("وقت الفجر", part = true).assertExists()

        described("حان وقت صلاة الفجر، الأذان الأول").performTouchInput { swipeRight() }
        later()
        assertEquals(AdhanSound.SECOND, session.adhanSound.builtIn)
        described("حان وقت صلاة الفجر، الأذان الثاني").performTouchInput { swipeRight() }
        later()
        assertEquals(AdhanSound.SYSTEM, session.adhanSound.builtIn)
        assertEquals("system", app.prefs.adhanSound.value)
        again("prayer-sound-system")
        described("حان وقت صلاة الفجر، صوت تنبيه النظام").performTouchInput { swipeLeft() }
        later()
        assertEquals(AdhanSound.SECOND, session.adhanSound.builtIn)
        described("الأذان الأول").performClick()
        later()
        assertEquals(AdhanSound.FIRST, session.adhanSound.builtIn)
    }

    private fun described(text: String, part: Boolean) = compose.onNodeWithContentDescription(text, substring = part)

    @Test fun onePreviewAtATime() {
        ShadowMediaPlayer.setMediaInfoProvider { ShadowMediaPlayer.MediaInfo(24_300, 0) }
        still()
        shot("prayer-sound-playing") { PrayerSoundScreen() }
        described("العصر").performClick()
        later(2_000)
        described("استماع إلى الأذان الأول").performClick()
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(9))
        later(300)
        described("إيقاف").assertExists()
        again("prayer-sound-playing")
        described("الأذان الثاني").performClick()
        later()
        described("استماع إلى الأذان الثاني").performClick()
        later(300)
        described("إيقاف").assertExists()
        described("المغرب").performClick()
        later(2_000)
        described("استماع إلى الأذان الثاني").assertExists()

        described("جرّب الإشعار الآن").performClick()
        later(700)
        described("إيقاف").assertExists()
        again("prayer-sound-banner")
        assertEquals(1, compose.onAllNodesWithText("حان وقت صلاة المغرب").fetchSemanticsNodes().size)
        later(5_000)
        assertEquals("the banner leaves by itself", 0, compose.onAllNodesWithText("حان وقت صلاة المغرب").fetchSemanticsNodes().size)
        shadowOf(Looper.getMainLooper()).idleFor(Duration.ofSeconds(30))
        later()
        described("استماع إلى الأذان الثاني").assertExists()
    }

    @Test fun soundPageOpensThePhonesOwnSettings() {
        still()
        shot("prayer-sound-day") { PrayerSoundScreen() }
        compose.onNodeWithText("غيّره من إعدادات الجوال").performClick()
        val intent = opened
        assertEquals(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS, intent.action)
        assertEquals(NoticeChannel.ADHAN_FIRST.id, intent.getStringExtra(Settings.EXTRA_CHANNEL_ID))
        described("خيارات صوت الأذان").performClick()
        later()
        compose.onNodeWithText("خلفية فاتحة").performClick()
        later(1_500)
        again("prayer-sound-day")
        described("خيارات صوت الأذان").performClick()
        later()
        compose.onNodeWithText("وضع عدم الإزعاج").performClick()
        assertEquals(Screen.FocusGuide, router.stack(WaqarTab.HOME).last())
    }

    // Large phone text

    @Composable
    private fun Large(content: @Composable () -> Unit) =
        CompositionLocalProvider(LocalDensity provides Density(LocalDensity.current.density, 1.6f), content = content)

    @Test fun largeSound() {
        still()
        shot("prayer-large-sound") { Large { PrayerSoundScreen() } }
        described("جرّب الإشعار الآن").performScrollTo()
        later()
        again("prayer-large-sound-end")
    }

    @Test fun largeLocation() {
        still()
        shot("prayer-large-location") { Large { PrayerLocationScreen() } }
        // A cut time would be read as another time.
        for (prayer in Prayer.entries) {
            val time = Arabic.clock(session.today!!.time(prayer), session.zone)
            val layouts = mutableListOf<TextLayoutResult>()
            compose.onAllNodesWithText(time, useUnmergedTree = true)[0].performSemanticsAction(SemanticsActions.GetTextLayoutResult) { it(layouts) }
            assertEquals("$time is cut", time.length, layouts.single().getLineEnd(0))
        }
        compose.onNodeWithText("كل المدن").performScrollTo()
        later()
        again("prayer-large-location-end")
        compose.onNodeWithText("موقعي تلقائيًا").performScrollTo().performClick()
        later()
        compose.onNodeWithText("حدّث موقعي وأنا مسافر").performScrollTo()
        later()
        again("prayer-large-location-automatic")
    }

    @Test fun largeAdvanced() = shot("prayer-large-advanced") { Large { PrayerAdvancedScreen() } }

    // Do Not Disturb

    @Test fun focusGuide() {
        shot("prayer-focus") { FocusGuideScreen() }
        compose.onNodeWithText("فتح إعدادات «عدم الإزعاج»").performClick()
        assertEquals("android.settings.ZEN_MODE_SETTINGS", opened.action)
    }

    @Test fun focusGuideDark() = shot("prayer-focus-charcoal", Look.CHARCOAL) { FocusGuideScreen() }
}
