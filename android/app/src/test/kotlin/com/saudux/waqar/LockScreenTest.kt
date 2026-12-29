package com.saudux.waqar

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationManager
import android.content.ComponentName
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.os.Looper
import android.service.quicksettings.TileService
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.PlaceSource
import com.saudux.waqar.core.ResolvedPlace
import com.saudux.waqar.core.WaqarTab
import com.saudux.waqar.core.WidgetDay
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.data.BackgroundLocation
import com.saudux.waqar.data.BackgroundLocation.Ask
import com.saudux.waqar.data.BackgroundLocation.Step
import com.saudux.waqar.data.LocationDriver
import com.saudux.waqar.data.TravelFixReceiver
import com.saudux.waqar.data.WaqarSession
import com.saudux.waqar.data.encode
import com.saudux.waqar.notify.LockNotice
import com.saudux.waqar.notify.LockNoticeClock
import com.saudux.waqar.quick.AdhkarTile
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.adhkar.TasbihActivity
import com.saudux.waqar.ui.adhkar.TasbihScreen
import com.saudux.waqar.ui.adhkar.tasbihWords
import com.saudux.waqar.ui.prayer.NotificationSettingsScreen
import com.saudux.waqar.ui.prayer.PrayerLocationScreen
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.robolectric.Robolectric
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config
import org.robolectric.shadow.api.Shadow
import org.robolectric.shadows.ShadowAlarmManager
import org.robolectric.shadows.ShadowTileService

/** The whole page in one picture, without scrolling. */
private const val TALL = "ar-rSA-w390dp-h1100dp-port-xhdpi"

/** D235: the next prayer on the lock screen, its switch and the «أذكار وقار» tile. D233: the location while travelling. */
class LockScreenTest : Shots() {
    private val riyadh = ZoneId.of("Asia/Riyadh")
    private val notices get() = shadowOf(app.getSystemService(NotificationManager::class.java))
    private val alarms get() = shadowOf(app.getSystemService(AlarmManager::class.java))
    private val lockAlarms get() = alarms.scheduledAlarms.filter { shadowOf(it.operation).savedIntent.component?.className == LockNoticeClock::class.java.name }
    private val lockNotice get() = notices.allNotifications.singleOrNull { it.channelId == LockNotice.CHANNEL }

    /** The app's own snapshot, with round times on Friday 23 October 2026 and the day after. */
    private val snapshot by lazy {
        val saved = WidgetSnapshot.parse(app.prefs.widgetSnapshot.value)!!
        fun LocalDate.at(time: LocalTime) = atTime(time).atZone(riyadh).toInstant().toEpochMilli()
        fun day(date: LocalDate) = WidgetDay(date.toString(), Prayer.entries.zip(listOf(LocalTime.of(4, 43), LocalTime.of(11, 38), LocalTime.of(14, 56),
            LocalTime.of(17, 21), LocalTime.of(18, 51))).associate { (p, t) -> p to date.at(t) }, date.at(LocalTime.of(6, 0)))
        val friday = LocalDate.of(2026, 10, 23)
        saved.copy(days = listOf(day(friday), day(friday.plusDays(1))))
    }
    private fun at(hour: Int, minute: Int = 0, second: Int = 0, day: Int = 23): Instant =
        LocalDate.of(2026, 10, day).atTime(hour, minute, second).atZone(riyadh).toInstant()

    private fun allowNotices() = shadowOf(app).grantPermissions(Manifest.permission.POST_NOTIFICATIONS)

    private fun waitUntil(what: String, done: () -> Boolean) {
        repeat(1_500) {
            shadowOf(Looper.getMainLooper()).idle()
            if (done()) return
            Thread.sleep(10)
        }
        error("never happened: $what")
    }

    // What the notice says

    @Test fun theNextPrayerAndTheTimeLeftAsInTheDesign() {
        val content = LockNotice.content(snapshot, at(13, 44))!!
        assertEquals(Prayer.ASR, content.prayer.prayer)
        assertEquals("العصر بعد ساعة و12 دقيقة", content.title)
        assertEquals("العصر 2:56 م · الرياض", content.text)
        // 126 of the 198 minutes from Dhuhr to Asr.
        assertEquals(636, content.progress)
        assertEquals("the words change as the next minute begins", at(13, 45), content.nextChange)
        assertFalse(content.countdown)
        // Counted up, as a countdown does.
        assertEquals("العصر بعد 56 دقيقة", LockNotice.content(snapshot, at(14, 0))!!.title)
        assertEquals("العصر بعد 57 دقيقة", LockNotice.content(snapshot, at(13, 59, 30))!!.title)
        assertEquals("العصر بعد دقيقة", LockNotice.content(snapshot, at(14, 55, 30))!!.title)
        assertEquals(at(14, 56), LockNotice.content(snapshot, at(14, 55, 30))!!.nextChange)
    }

    @Test fun atTheAdhanItRollsToTheNextPrayerAndOverMidnight() {
        val after = LockNotice.content(snapshot, at(14, 56))!!
        assertEquals(Prayer.MAGHRIB, after.prayer.prayer)
        assertEquals(0, after.progress)
        assertEquals("المغرب بعد ساعتين و25 دقيقة", after.title)
        val night = LockNotice.content(snapshot, at(23, 0))!!
        assertEquals(Prayer.FAJR, night.prayer.prayer)
        assertEquals(at(4, 43, day = 24), night.prayer.time)
        assertEquals("الفجر 4:43 ص · الرياض", night.text)
        assertTrue(night.progress in 1..999)
        assertNull("after the last stored day, nothing is made up", LockNotice.content(snapshot, at(19, 0, day = 24)))
        assertNull(LockNotice.content(null, at(12, 0)))
    }

    @Test fun withoutExactAlarmsTheSystemClockCountsInstead() {
        val content = LockNotice.content(snapshot, at(13, 44), exact = false)!!
        assertTrue(content.countdown)
        assertEquals("العصر 2:56 م", content.title)
        assertEquals("الرياض", content.text)
        assertEquals(at(13, 54), content.nextChange)
        assertEquals(at(14, 56), LockNotice.content(snapshot, at(14, 50), exact = false)!!.nextChange)
    }

    // On the phone

    @Test fun itStaysQuietlyOnTheLockScreenWithAPlainAlarmEachMinute() {
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        LockNotice.refresh(app)
        assertNull("not allowed, so not shown", lockNotice)
        assertEquals(0, lockAlarms.size)
        allowNotices()
        LockNotice.refresh(app)
        val shown = lockNotice!!
        assertTrue(shown.flags and Notification.FLAG_ONGOING_EVENT != 0)
        assertEquals(Notification.VISIBILITY_PUBLIC, shown.visibility)
        assertEquals(LockNotice.PROGRESS_MAX, shown.extras.getInt(Notification.EXTRA_PROGRESS_MAX))
        val expected = LockNotice.content(WidgetSnapshot.parse(app.prefs.widgetSnapshot.value), Instant.now())!!
        assertEquals(expected.title, shown.extras.getString(Notification.EXTRA_TITLE))
        assertEquals(expected.text, shown.extras.getString(Notification.EXTRA_TEXT))
        val channel = app.getSystemService(NotificationManager::class.java).getNotificationChannel(LockNotice.CHANNEL)
        assertEquals(NotificationManager.IMPORTANCE_LOW, channel.importance)
        assertEquals(Notification.VISIBILITY_PUBLIC, channel.lockscreenVisibility)
        assertNull("silent", channel.sound)
        val alarm = lockAlarms.single()
        assertEquals("never wakes the phone", AlarmManager.RTC, alarm.type)
        assertTrue(alarm.triggerAtMs - System.currentTimeMillis() in 0..60_000)
        // The alarm moves it on, and sets the next one.
        alarm.operation!!.send()
        waitUntil("the next minute's alarm") { lockAlarms.size == 1 && lockAlarms.single().triggerAtMs > System.currentTimeMillis() }
        assertNotNull(lockNotice)
    }

    @Test fun theSwitchRemovesItAndItsAlarm() {
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        allowNotices()
        LockNotice.refresh(app)
        assertNotNull(lockNotice)
        LockNotice.turnOff(app)
        assertNull(lockNotice)
        assertEquals(0, lockAlarms.size)
        // Nothing brings it back while it is off: not the session, not a stray alarm.
        app.session.readPermissions()
        app.sendBroadcast(android.content.Intent(app, LockNoticeClock::class.java).setAction(LockNoticeClock.ACTION_TICK))
        shadowOf(Looper.getMainLooper()).idle()
        Thread.sleep(200)
        shadowOf(Looper.getMainLooper()).idle()
        assertNull(lockNotice)
        LockNotice.turnOn(app)
        assertNotNull(lockNotice)
        assertEquals(1, lockAlarms.size)
    }

    @Test fun swipedAwayItWaitsForTheAdhanAndATapOpensHome() {
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        allowNotices()
        LockNotice.refresh(app)
        val shown = lockNotice!!
        app.router.open(WaqarTab.MORE)
        Robolectric.buildActivity(MainActivity::class.java, shadowOf(shown.contentIntent).savedIntent).create()
        assertEquals(WaqarTab.HOME, app.router.tab)
        assertTrue(app.router.stack(WaqarTab.HOME).isEmpty())
        shown.deleteIntent.send()
        shadowOf(Looper.getMainLooper()).idle()
        assertNull(lockNotice)
        val adhan = app.session.upcoming!!.time.toEpochMilli()
        assertEquals(adhan.toString(), app.prefs.lockNoticeHiddenUntil.value)
        assertEquals("it comes back at the adhan", adhan, lockAlarms.single().triggerAtMs)
    }

    // The tile

    @Test @Config(sdk = [33]) fun theTileOpensTheCounterAfterUnlocking() {
        val tile = Robolectric.buildService(AdhkarTile::class.java).create().get()
        val shadow = Shadow.extract<ShadowTileService>(tile)
        shadow.setLocked(true)
        tile.onClick()
        assertFalse("Android asked to unlock first", tile.isLocked)
        val opened = shadowOf(app).nextStartedActivity
        assertEquals(ComponentName(app, TasbihActivity::class.java), opened.component)
        val service = app.packageManager.getServiceInfo(ComponentName(app, AdhkarTile::class.java), PackageManager.GET_META_DATA)
        assertEquals(Manifest.permission.BIND_QUICK_SETTINGS_TILE, service.permission)
        assertEquals("أذكار وقار", service.loadLabel(app.packageManager).toString())
        assertEquals("اضغط وعدّ", app.getString(R.string.tile_adhkar_subtitle))
        assertTrue(app.packageManager.queryIntentServices(android.content.Intent(TileService.ACTION_QS_TILE).setPackage(app.packageName), 0)
            .any { it.serviceInfo.name == AdhkarTile::class.java.name })
    }

    @Test fun theCounterCountsToAHundred() {
        shot("lock-tasbih") { TasbihScreen(onBack = {}) }
        compose.onNodeWithText("التسبيح").assertExists()
        compose.onNodeWithText("اضغط وعدّ").assertExists()
        // The approved words of H91, a hundred times.
        val (words, target) = tasbihWords(app)!!
        assertEquals(100, target)
        assertEquals("سبحان الله وبحمده", words.filter { it !in '\u064B'..'\u0652' && it != '\u0670' })
        compose.onNodeWithText(words).assertExists()
        compose.onNodeWithTag("tasbih.counter").assert(androidx.compose.ui.test.SemanticsMatcher.expectValue(androidx.compose.ui.semantics.SemanticsProperties.StateDescription, "0 من 100"))
        repeat(3) { compose.onNodeWithTag("tasbih.counter").performClick() }
        compose.waitForIdle()
        compose.onNodeWithTag("tasbih.counter").assert(androidx.compose.ui.test.SemanticsMatcher.expectValue(androidx.compose.ui.semantics.SemanticsProperties.StateDescription, "3 من 100"))
        again("lock-tasbih-3")
    }

    /** D272: the beads at the top of the adhkar page open the same counter. */
    @Test fun theAdhkarPageOpensTheCounter() {
        shot("adhkar-tasbih") { com.saudux.waqar.ui.adhkar.AdhkarScreen() }
        compose.onNodeWithTag("adhkar.tasbih").performClick()
        assertEquals(ComponentName(app, TasbihActivity::class.java), shadowOf(app).nextStartedActivity.component)
    }

    @Test fun theCounterInTheOliveLook() { shot("lock-tasbih-olive", Look.OLIVE) { TasbihScreen(onBack = {}) }; repeat(33) { compose.onNodeWithTag("tasbih.counter").performClick() }; again("lock-tasbih-olive") }

    @Test fun theTasbihWindowOpensAndGoesBack() {
        val activity = Robolectric.buildActivity(TasbihActivity::class.java).setup().get()
        assertFalse(activity.isFinishing)
    }

    // The switch in «التنبيهات»

    @Test @Config(qualifiers = TALL) fun theSwitchOnTheNotificationsPage() {
        allowNotices()
        app.session.readPermissions()
        shot("lock-switch-on") { NotificationSettingsScreen() }
        compose.onNodeWithText("الصلاة القادمة على شاشة القفل").assertExists()
        again("lock-switch-on")
        compose.onNodeWithTag("notifications.lockNotice").performClick()
        compose.waitForIdle()
        assertFalse(app.prefs.lockNotice.value)
        assertNull(lockNotice)
        again("lock-switch-off")
        compose.onNodeWithTag("notifications.lockNotice").performClick()
        compose.waitForIdle()
        assertTrue(app.prefs.lockNotice.value)
        assertNotNull(lockNotice)
    }

    @Test @Config(qualifiers = TALL) fun withoutThePermissionTheSwitchSaysSo() {
        shot("lock-switch-needs-permission") { NotificationSettingsScreen() }
        // D245: the Ramadan countdown row under it says the same, so look in the lock notice's own row.
        compose.onNodeWithTag("notifications.lockNotice").assert(hasText("يحتاج إذن الإشعارات", substring = true))
        again("lock-switch-needs-permission")
    }

    // D233: the location while travelling

    @Test fun theBackgroundIsTheSecondStepOnlyAfterTheLocation() {
        assertEquals(Step.ASK_LOCATION, BackgroundLocation.step(34, location = false, background = false, declined = false))
        assertEquals(Step.ASK_LOCATION, BackgroundLocation.step(34, location = false, background = true, declined = false))
        assertEquals(Step.EXPLAIN, BackgroundLocation.step(34, location = true, background = false, declined = false))
        assertEquals(Step.NOT_NOW, BackgroundLocation.step(34, location = true, background = false, declined = true))
        assertEquals(Step.READY, BackgroundLocation.step(34, location = true, background = true, declined = false))
        assertEquals("before Android 10 the location is enough", Step.READY, BackgroundLocation.step(28, location = true, background = false, declined = false))
        assertEquals(Ask.SYSTEM_QUESTION, BackgroundLocation.ask(29, refused = false))
        assertEquals("Android 11 and later send the user to its page", Ask.SYSTEM_PAGE, BackgroundLocation.ask(30, refused = false))
        assertEquals(Ask.SYSTEM_PAGE, BackgroundLocation.ask(36, refused = false))
        assertEquals(Ask.APP_SETTINGS, BackgroundLocation.ask(34, refused = true))
        assertTrue("السماح طوال الوقت" in BackgroundLocation.line(Ask.SYSTEM_PAGE))
        val asked = app.packageManager.getPackageInfo(app.packageName, PackageManager.GET_PERMISSIONS).requestedPermissions!!.toList()
        assertTrue(Manifest.permission.ACCESS_BACKGROUND_LOCATION in asked)
    }

    /** The app as it starts with a place saved by an earlier launch, in automatic mode. */
    private fun startedAt(place: ResolvedPlace): WaqarSession {
        app.prefs.locationMode.value = "automatic"
        app.prefs.lastPlace.encode(ResolvedPlace.serializer(), place)
        val restored = WaqarSession(app, app.prefs, app.library)
        await { restored.load() }
        WaqarApp::class.java.getDeclaredField("session\$delegate").apply { isAccessible = true }.set(app, lazyOf(restored))
        restored.readPermissions()
        return restored
    }

    @Test @Config(qualifiers = TALL) fun theCardExplainsBeforeAndroidAsks() {
        shadowOf(app).grantPermissions(LocationDriver.PERMISSION)
        startedAt(ResolvedPlace(24.71, 46.68, "Asia/Riyadh", "SA", "الرياض", PlaceSource.GEOCODER, 0))
        compose.mainClock.autoAdvance = false
        shot("travel-background-ask") { PrayerLocationScreen() }
        compose.mainClock.advanceTimeBy(2_000)
        compose.onNodeWithText("افتح صفحة الإذن").assertExists()
        compose.onNodeWithText("يُحدَّث موقعك عندما تفتح وقار").assertExists()
        again("travel-background-ask")
        compose.onNodeWithText("ليس الآن").performClick()
        compose.mainClock.advanceTimeBy(1_000)
        assertTrue(app.prefs.backgroundLocationDeclined.value)
        assertEquals(0, compose.onAllNodes(androidx.compose.ui.test.hasTestTag("location.background")).fetchSemanticsNodes().size)
    }

    @Test fun withTheBackgroundAFixWhileTravellingMovesTheCity() {
        shadowOf(app).grantPermissions(LocationDriver.PERMISSION, BackgroundLocation.PERMISSION)
        val manager = shadowOf(app.getSystemService(LocationManager::class.java))
        manager.setProviderEnabled(LocationManager.NETWORK_PROVIDER, true)
        val session = startedAt(ResolvedPlace(24.71, 46.68, "Asia/Riyadh", "SA", "الرياض", PlaceSource.GEOCODER, 0))
        assertTrue(session.backgroundLocationAllowed)
        val requests = manager.getLegacyLocationRequests(LocationManager.NETWORK_PROVIDER)
        assertEquals("one request, a few kilometres apart", 1, requests.size)
        assertTrue(manager.getLocationUpdatePendingIntents(LocationManager.NETWORK_PROVIDER).single().isBroadcast)
        val riyadhIsha = session.days.first().time(Prayer.ISHA)
        manager.simulateLocation(Location(LocationManager.NETWORK_PROVIDER).apply {
            latitude = 21.49; longitude = 39.19; accuracy = 1_500f; time = System.currentTimeMillis()
        })
        waitUntil("Jeddah's times") { app.session.place?.cityName == "جدة" }
        assertTrue("new times for the new city", app.session.days.first().time(Prayer.ISHA) != riyadhIsha)
        assertEquals("جدة", WidgetSnapshot.parse(app.prefs.widgetSnapshot.value)!!.city)
        // A city chosen by hand stops it.
        app.session.selectCity(app.session.cities!!.search("الرياض").first())
        assertTrue(manager.getLocationUpdatePendingIntents(LocationManager.NETWORK_PROVIDER).isEmpty())
        assertEquals(TravelFixReceiver.ACTION, shadowOf(TravelFixReceiver.pending(app)).savedIntent.action)
    }

    @Test @Config(qualifiers = TALL) fun withTheBackgroundTheCardSaysItFollowsTheTrip() {
        shadowOf(app).grantPermissions(LocationDriver.PERMISSION, BackgroundLocation.PERMISSION)
        startedAt(ResolvedPlace(24.71, 46.68, "Asia/Riyadh", "SA", "الرياض", PlaceSource.GEOCODER, 0))
        compose.mainClock.autoAdvance = false
        shot("travel-background-on") { PrayerLocationScreen() }
        compose.mainClock.advanceTimeBy(2_000)
        compose.onNodeWithText("يُحدَّث موقعك وأنت مسافر، حتى لو كان وقار مغلقًا").assertExists()
        assertEquals(0, compose.onAllNodes(androidx.compose.ui.test.hasTestTag("location.background")).fetchSemanticsNodes().size)
        again("travel-background-on")
    }
}
