package com.saudux.waqar

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationManager
import android.content.Intent
import android.os.Looper
import android.provider.Settings
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeLeft
import androidx.compose.ui.test.swipeRight
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import com.saudux.waqar.core.IqamaRule
import com.saudux.waqar.core.NoticeKind
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.ShareKind
import com.saudux.waqar.notify.AdhanSound
import com.saudux.waqar.notify.NoticeChannel
import com.saudux.waqar.notify.NoticeReceiver
import com.saudux.waqar.notify.NoticeScheduler
import com.saudux.waqar.notify.ReplanReceiver
import com.saudux.waqar.ui.Look
import com.saudux.waqar.ui.Router
import com.saudux.waqar.ui.Screen
import com.saudux.waqar.ui.WaqarPalette
import com.saudux.waqar.ui.prayer.IqamaSettingsScreen
import com.saudux.waqar.ui.prayer.NotificationSettingsScreen
import com.saudux.waqar.ui.prayer.ReminderDayMarks
import com.saudux.waqar.ui.prayer.ReminderKindSettings
import com.saudux.waqar.ui.prayer.ReminderWords
import java.time.Duration
import java.time.Instant
import java.time.LocalTime
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.robolectric.Robolectric
import org.robolectric.Shadows.shadowOf
import org.robolectric.shadows.ShadowAlarmManager

@Suppress("DEPRECATION")
class RemindersTest : Shots() {
    private val session get() = app.session

    /** The lock screen's own notice and its alarm (D235) have their tests in LockScreenTest; here they would only be counted. */
    @Before fun withoutTheLockNotice() {
        app.prefs.lockNotice.value = false
        // Design 107: nor the Ramadan countdown, when the tests run in Ramadan.
        app.prefs.ramadanNotice.value = false
    }
    private val alarms get() = shadowOf(app.getSystemService(AlarmManager::class.java))
    private val notices get() = shadowOf(app.getSystemService(NotificationManager::class.java))
    private val every = setOf(NoticeKind.BEFORE_PRAYER, NoticeKind.ADHAN, NoticeKind.IQAMA, NoticeKind.MORNING_ADHKAR, NoticeKind.EVENING_ADHKAR,
        NoticeKind.DAILY_QURAN, NoticeKind.LAST_THIRD, NoticeKind.FRIDAY, NoticeKind.IFTAR)

    private fun turnOn(vararg kinds: NoticeKind) {
        session.readPermissions()
        for (kind in every) if ((kind in kinds) != (kind in session.enabledKinds)) session.toggleNotice(kind)
    }

    private fun waitUntil(what: String, done: () -> Boolean) {
        repeat(1_000) {
            shadowOf(Looper.getMainLooper()).idle()
            if (done()) return
            Thread.sleep(10)
        }
        error("never happened: $what")
    }

    private fun alarmIntents(): List<Intent> = alarms.scheduledAlarms.map { shadowOf(it.operation).savedIntent }
    private fun plannedIntents() = alarmIntents().filter { it.action != ReplanReceiver.ACTION_WAKE }
    /** Android 13 and later: nothing is shown without it. */
    private fun allowNotices() = shadowOf(app).grantPermissions(Manifest.permission.POST_NOTIFICATIONS)
    private fun planNow() = await { session.replanNow() }

    // Alarms

    @Test fun aRestartAndAClockOrZoneChangePlanEverythingAgain() {
        turnOn(NoticeKind.ADHAN)
        planNow()
        val wanted = plannedIntents().map { it.action }.toSet()
        assertTrue(wanted.size in 10..15)
        for (event in listOf(Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED, Intent.ACTION_TIMEZONE_CHANGED, Intent.ACTION_TIME_CHANGED,
            AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED)) {
            alarms.scheduledAlarms.toList().forEach { app.getSystemService(AlarmManager::class.java).cancel(it.operation!!) }
            assertEquals(0, alarms.scheduledAlarms.size)
            app.sendBroadcast(Intent(event).setPackage(app.packageName))
            waitUntil(event) { plannedIntents().map { it.action }.toSet() == wanted }
        }
    }

    @Test fun aNoticeShowsThenPlansTheNextOnesAndAnOldOneOnlyPlans() {
        turnOn(NoticeKind.ADHAN, NoticeKind.BEFORE_PRAYER)
        planNow()
        val adhan = plannedIntents().first { it.getStringExtra(NoticeReceiver.KIND) == "adhan" }
        val before = plannedIntents().first { it.getStringExtra(NoticeReceiver.KIND) == "before_prayer" }
        assertEquals(10, Duration.ofMillis(before.getLongExtra(NoticeReceiver.UNTIL, 0) - before.getLongExtra(NoticeReceiver.TIME, 0)).toMinutes())
        fun deliver(notice: Intent, until: Duration) {
            app.getSystemService(NotificationManager::class.java).cancelAll()
            alarms.scheduledAlarms.toList().forEach { app.getSystemService(AlarmManager::class.java).cancel(it.operation!!) }
            app.sendBroadcast(Intent(notice).putExtra(NoticeReceiver.UNTIL, Instant.now().plus(until).toEpochMilli()))
            waitUntil("planned again after a notice") { plannedIntents().isNotEmpty() }
        }
        deliver(adhan, Duration.ofMinutes(60))
        assertEquals("not allowed, so not shown", 0, notices.allNotifications.size)
        allowNotices()
        deliver(adhan, Duration.ofMinutes(60))
        val shown = notices.allNotifications.single()
        assertEquals(adhan.getStringExtra(NoticeReceiver.TITLE), shown.extras.getString(Notification.EXTRA_TITLE))
        assertEquals(NoticeChannel.ADHAN_FIRST.id, shown.channelId)
        deliver(adhan, Duration.ofSeconds(-1))
        assertEquals("too late to be useful", 0, notices.allNotifications.size)
        deliver(before, Duration.ofSeconds(200))
        assertEquals("تبقّى 4 دقائق على الأذان.", notices.allNotifications.single().extras.getString(Notification.EXTRA_TEXT))
        // Turned off while Android held it back.
        turnOn(NoticeKind.ADHAN)
        deliver(before, Duration.ofSeconds(200))
        assertEquals(0, notices.allNotifications.size)
    }

    @Test fun aLateAlarmIsNotCancelledByANewPlan() {
        turnOn(NoticeKind.ADHAN)
        planNow()
        val plan = session.plannedNotices()
        val scheduler = NoticeScheduler(app, app.prefs)
        val due = plan.first().copy(id = "waqar.phase07.due", date = Instant.now().plusMillis(400))
        scheduler.replace(listOf(due) + plan, AdhanSound.FIRST)
        Thread.sleep(500)
        scheduler.replace(plan, AdhanSound.FIRST)
        assertTrue("held back by Android, still to come", plannedIntents().any { it.action == due.id })
        assertEquals(plan.size + 1, plannedIntents().size)
        assertTrue(app.prefs.scheduledIds.value.split(',').none { it.startsWith(due.id) })
    }

    @Test fun remindersGoOnWhenTheAppIsNeverOpened() {
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        turnOn(NoticeKind.ADHAN)
        val scheduler = NoticeScheduler(app, app.prefs)
        // As after Friday's only reminder: nothing in the coming days.
        scheduler.replace(emptyList(), AdhanSound.FIRST)
        val wake = alarms.scheduledAlarms.single()
        assertEquals(24.0, Duration.ofMillis(wake.triggerAtMs - System.currentTimeMillis()).toMinutes() / 60.0, 0.1)
        wake.operation!!.send()
        waitUntil("the wake-up plans the next days") { plannedIntents().size >= 10 }
        assertEquals("exact alarms vanish with their permission, so a plain one stays behind them", 1, alarmIntents().count { it.action == ReplanReceiver.ACTION_WAKE })
        ShadowAlarmManager.setCanScheduleExactAlarms(false)
        planNow()
        assertEquals(0, alarmIntents().count { it.action == ReplanReceiver.ACTION_WAKE })
        turnOn()
        planNow()
        assertEquals("nothing is on, so nothing wakes the phone", 0, alarms.scheduledAlarms.size)
    }

    @Test fun channelsAndTheFridayButtons() {
        val channels = app.getSystemService(NotificationManager::class.java)
        for (channel in NoticeChannel.entries) channels.getNotificationChannel(channel.id).let {
            assertEquals(channel.title, it.name); assertEquals(NotificationManager.IMPORTANCE_HIGH, it.importance); assertTrue(it.shouldVibrate())
        }
        assertTrue(channels.getNotificationChannel(NoticeChannel.BEFORE_FAJR.id).sound.toString().endsWith("raw/waqar_fajr_alert"))
        turnOn(NoticeKind.FRIDAY)
        allowNotices()
        app.sendBroadcast(Intent(app, NoticeReceiver::class.java).setAction("waqar.phase07.test.friday.daily").putExtra(NoticeReceiver.KIND, "friday")
            .putExtra(NoticeReceiver.TITLE, "يوم الجمعة").putExtra(NoticeReceiver.CHANNEL, NoticeChannel.REMINDERS.id)
            .putExtra(NoticeReceiver.UNTIL, System.currentTimeMillis() + 60_000))
        waitUntil("the Friday notice") { notices.allNotifications.isNotEmpty() }
        val buttons = notices.allNotifications.single().actions
        assertEquals(listOf("شارك بطاقة الجمعة", "افتح سورة الكهف"), buttons.map { it.title.toString() })
        fun opened(button: Notification.Action): Screen {
            Robolectric.buildActivity(MainActivity::class.java, shadowOf(button.actionIntent).savedIntent).create()
            return app.router.stack(app.router.tab).last()
        }
        assertEquals(Screen.Share(ShareKind.FRIDAY), opened(buttons[0]))
        assertTrue("the notice leaves with its button", notices.allNotifications.isEmpty())
        assertEquals(293, (opened(buttons[1]) as Screen.Reader).page)
    }

    // Words

    @Test fun wordsForSpansAndTheDay() {
        assertEquals(listOf("بساعة و8 دقائق", "بساعتين", "بـ 3 ساعات و58 دقيقة", "بـ 49 دقيقة", "بـ 11 ساعة ودقيقتين"),
            listOf(68, 120, 238, 49, 662).map(ReminderWords::by))
        val marks = ReminderDayMarks.of(session.days, session.zone)!!
        val (fajr, sunrise, dhuhr) = marks.events.map { it.minute }
        assertEquals("مع أذان الظهر", marks.relation(dhuhr))
        assertEquals("بعد الشروق بساعة و25 دقيقة", marks.relation(sunrise + 85))
        assertEquals("قبل أذان الظهر بـ 20 دقيقة", marks.relation(dhuhr - 20))
        assertEquals("قبل أذان الفجر بـ 3 ساعات", marks.relation(fajr - 180))
        assertEquals(listOf(0f, 1 / 7f, 2 / 7f, 1f), listOf(0, fajr, sunrise, 1440).map { marks.position(it.toFloat()) })
        assertEquals(listOf("12:05", "12:30", "8:00"), listOf(5, 750, 1200).map(ReminderDayMarks::clock))
    }

    // Screens

    @Test fun tilesSaveAndALongPressOpensTheSettings() {
        turnOn(NoticeKind.ADHAN)
        shot("reminders-night") { NotificationSettingsScreen() }
        compose.onNodeWithTag("notice.morning_adhkar").performClick()
        compose.waitForIdle()
        assertEquals(setOf(NoticeKind.ADHAN, NoticeKind.MORNING_ADHKAR), session.enabledKinds)
        compose.onNodeWithTag("notice.adhan").performTouchInput { longClick() }
        compose.onNodeWithTag("notice.iqama").performTouchInput { longClick() }
        compose.waitForIdle()
        assertEquals(listOf(Screen.PrayerSound, Screen.IqamaSettings), router.stack(router.tab).toList())
        assertEquals("a long press does not turn it off", setOf(NoticeKind.ADHAN, NoticeKind.MORNING_ADHKAR), session.enabledKinds)
        compose.onNodeWithContentDescription("خيارات التنبيهات").performClick()
        compose.onNodeWithText("شغّل كل التنبيهات").performClick()
        compose.waitForIdle()
        assertEquals(every, session.enabledKinds)
        compose.onNodeWithTag("notice.friday").performTouchInput { longClick() }
        compose.onNodeWithTag("notice.time.friday").performScrollTo().assertIsDisplayed()
    }

    @Test fun permissionThenExactAlarms() {
        notices.setNotificationsEnabled(false)
        session.readPermissions()
        shot("reminders-ask") { NotificationSettingsScreen() }
        compose.onNodeWithText("طلب إذن الإشعارات").assertIsDisplayed()
        app.prefs.askedForNotifications.value = true
        compose.onNodeWithText("فتح إعدادات الجهاز").performClick()
        shadowOf(compose.activity).nextStartedActivity.let {
            assertEquals(Settings.ACTION_APP_NOTIFICATION_SETTINGS, it.action); assertEquals(app.packageName, it.getStringExtra(Settings.EXTRA_APP_PACKAGE))
        }
        again("reminders-refused")
        notices.setNotificationsEnabled(true)
        session.refreshWhenOpened()
        waitUntil("the permission is read again") { session.notificationsAllowed }
        assertEquals("the first grant turns on three kinds", NoticeKind.afterFirstGrant, session.enabledKinds)
        compose.onNodeWithText("السماح بالمنبّهات").performClick()
        assertEquals(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, shadowOf(compose.activity).nextStartedActivity.action)
        again("reminders-exact")
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        session.readPermissions()
        compose.onNodeWithText("السماح بالمنبّهات").assertDoesNotExist()
    }

    @Test fun dayBackgroundAndEverythingOff() {
        ShadowAlarmManager.setCanScheduleExactAlarms(true)
        turnOn(*every.toTypedArray())
        app.prefs.settingsNight.value = false
        shot("reminders-day") { NotificationSettingsScreen() }
        turnOn()
        app.prefs.settingsNight.value = true
        compose.onNodeWithText("--:--").assertDoesNotExist()
        compose.onNodeWithText("لا توجد تنبيهات قادمة").assertIsDisplayed()
        again("reminders-off")
    }

    @Test fun largeTextScrolls() {
        turnOn(*every.toTypedArray())
        var iqama by mutableStateOf(false)
        shot("reminders-large") {
            CompositionLocalProvider(LocalDensity provides Density(LocalDensity.current.density, 1.8f)) {
                if (iqama) IqamaSettingsScreen() else NotificationSettingsScreen()
            }
        }
        compose.onNodeWithTag("notice.iftar").performScrollTo().assertIsDisplayed()
        again("reminders-large-end")
        session.setIqamaRule(Prayer.entries.first { session.today!!.time(it) > Instant.now() || it == Prayer.ISHA }, IqamaRule.MinutesAfterAdhan(20))
        iqama = true
        again("iqama-large")
        compose.onNodeWithTag("iqama.toggle").performScrollTo().assertIsDisplayed()
    }

    private fun sheets(name: String, look: Look) {
        turnOn(*every.toTypedArray())
        var kind by mutableStateOf(NoticeKind.MORNING_ADHKAR)
        shot("$name-morning_adhkar", look) {
            Box(Modifier.fillMaxSize().background(WaqarPalette.cream), Alignment.BottomCenter) { ReminderKindSettings(kind) {} }
        }
        for (next in listOf(NoticeKind.EVENING_ADHKAR, NoticeKind.DAILY_QURAN, NoticeKind.LAST_THIRD, NoticeKind.BEFORE_PRAYER, NoticeKind.FRIDAY, NoticeKind.IFTAR)) {
            kind = next
            again("$name-${next.id}")
        }
    }

    @Test fun sheetsLight() = sheets("sheet", Look.LIGHT)
    @Test fun sheetsOlive() = sheets("sheet-olive", Look.OLIVE)

    @Test fun sheetsWithLargeText() {
        turnOn(*every.toTypedArray())
        var kind by mutableStateOf(NoticeKind.DAILY_QURAN)
        shot("sheet-large-daily_quran") {
            CompositionLocalProvider(LocalDensity provides Density(LocalDensity.current.density, 1.6f)) { ReminderKindSettings(kind) {} }
        }
        for (next in listOf(NoticeKind.LAST_THIRD, NoticeKind.BEFORE_PRAYER)) { kind = next; again("sheet-large-${next.id}") }
    }

    @Test fun theRulerTheChoicesAndSave() {
        turnOn(NoticeKind.EVENING_ADHKAR)
        var closed = 0
        var kind by mutableStateOf(NoticeKind.EVENING_ADHKAR)
        shot("ruler-before") { ReminderKindSettings(kind) { closed++ } }
        compose.onNodeWithText("30 د").performClick()
        compose.waitForIdle()
        assertEquals("only «حفظ» saves", null, session.reminderOptions.eveningAdhkarMinutesAfterAsr)
        compose.onNodeWithTag("notice.save").performClick()
        assertEquals(30, session.reminderOptions.eveningAdhkarMinutesAfterAsr); assertEquals(1, closed)
        // Right to left: later minutes are on the left, so pulling to the right goes forward.
        compose.onNodeWithTag("notice.ruler").performTouchInput { swipeRight(centerX, centerX + 80.dp.toPx(), 600) }
        compose.waitForIdle()
        compose.onNodeWithTag("notice.save").performClick()
        val pulled = session.reminderOptions.eveningAdhkarMinutesAfterAsr!!
        assertTrue("moved to $pulled", pulled in 33..45)
        compose.onNodeWithTag("notice.ruler").performSemanticsAction(SemanticsActions.SetProgress) { set -> set(12f) }
        compose.waitForIdle()
        compose.onNodeWithTag("notice.save").performClick()
        assertEquals(12, session.reminderOptions.eveningAdhkarMinutesAfterAsr)
        again("ruler-after")
        compose.onNodeWithTag("notice.sheet.toggle").assertIsOn().performClick().assertIsOff()
        again("ruler-off")
        compose.onNodeWithText("30 د").performTouchInput { down(center); up() }
        compose.onNodeWithTag("notice.save").performClick()
        assertEquals("out of reach while the notice is off", 12, session.reminderOptions.eveningAdhkarMinutesAfterAsr)

        session.saveReminderOptions(session.reminderOptions.copy(dailyQuranHour = 21, dailyQuranMinute = 13))
        kind = NoticeKind.DAILY_QURAN
        compose.waitForIdle()
        compose.onNodeWithTag("notice.sheet.toggle").performClick()
        compose.waitForIdle()
        assertTrue(NoticeKind.DAILY_QURAN in session.enabledKinds)
        assertEquals("the nearest bead", LocalTime.of(21, 15), session.reminderOptions.dailyQuran)
        kind = NoticeKind.LAST_THIRD
        compose.waitForIdle()
        compose.onNodeWithTag("notice.sheet.toggle").performClick()
        compose.onNodeWithText("60 د").performClick()
        compose.waitForIdle()
        compose.onNodeWithTag("notice.save").performClick()
        assertEquals(60, session.reminderOptions.lastThirdMinutesAfterStart)
    }

    @Test fun eachPrayerAndTheFastingDaysSave() {
        turnOn(NoticeKind.BEFORE_PRAYER)
        var kind by mutableStateOf(NoticeKind.BEFORE_PRAYER)
        shot("before-prayer") { ReminderKindSettings(kind) {} }
        repeat(2) { compose.onAllNodesWithTag("plus", useUnmergedTree = true)[0].performClick() }
        compose.onAllNodesWithTag("minus", useUnmergedTree = true)[2].performClick()
        compose.onNodeWithTag("notice.minutesBefore.isha").performSemanticsAction(SemanticsActions.SetProgress) { it(2f) }
        compose.waitForIdle()
        assertEquals(listOf(12, 10, 9, 10, 2), Prayer.entries.map(session.reminderOptions::minutesBefore))
        again("before-prayer-changed")
        kind = NoticeKind.IFTAR
        compose.waitForIdle()
        compose.onNodeWithTag("fasting.1").performClick().assertIsOn()
        assertEquals(setOf(session.fastingCandidateDays[1]), session.fastingDays)
    }

    @Test fun iqamaByMinutesOrAFixedTime() {
        session.setIqamaRule(Prayer.FAJR, IqamaRule.MinutesAfterAdhan(25))
        shot("iqama-none") { IqamaSettingsScreen() }
        compose.onNodeWithTag("iqama.prayer.dhuhr").performClick()
        compose.waitForIdle()
        compose.onNodeWithTag("iqama.toggle").performClick()
        compose.onNodeWithContentDescription("أكثر بدقيقة").performClick()
        compose.waitForIdle()
        assertEquals(IqamaRule.MinutesAfterAdhan(11), session.iqamaRules[Prayer.DHUHR])
        again("iqama-after-adhan")
        compose.onNodeWithContentDescription("خيارات الإقامة").performClick()
        compose.onNodeWithText("وقت ثابت").performClick()
        compose.waitForIdle()
        val at = session.today!!.time(Prayer.DHUHR).plusSeconds(11 * 60).atZone(session.zone)
        assertEquals(IqamaRule.FixedTime(at.hour, at.minute), session.iqamaRules[Prayer.DHUHR])
        compose.onNodeWithContentDescription("أبكر بدقيقة").performClick()
        app.prefs.settingsNight.value = false
        again("iqama-fixed-day")
        compose.onNodeWithContentDescription("خيارات الإقامة").performClick()
        compose.onNodeWithText("بعد الأذان").performClick()
        compose.waitForIdle()
        assertEquals(IqamaRule.MinutesAfterAdhan(10), session.iqamaRules[Prayer.DHUHR])
        // The next prayer is on the left, so the page is pulled to the right.
        compose.onNodeWithTag("iqama.clock").performTouchInput { swipeRight() }
        compose.waitForIdle()
        compose.onNodeWithText("تذكير إقامة العصر متوقف").assertIsDisplayed()
        compose.onNodeWithTag("iqama.clock").performTouchInput { swipeLeft() }
        compose.onNodeWithTag("iqama.clock").performTouchInput { swipeLeft() }
        compose.waitForIdle()
        compose.onNodeWithText("إقامة الفجر · بعد الأذان بـ 25 دقيقة").assertIsDisplayed()
        compose.mainClock.autoAdvance = false
        compose.onNodeWithTag("iqama.try").performClick()
        compose.mainClock.advanceTimeBy(1_200)
        compose.onNodeWithTag("iqama.island").assertIsDisplayed()
        again("iqama-trial")
        compose.mainClock.advanceTimeBy(4_000)
        compose.onNodeWithTag("iqama.island").assertDoesNotExist()
        // Holding + repeats.
        compose.onNodeWithContentDescription("أكثر بدقيقة").performTouchInput { down(center) }
        compose.mainClock.advanceTimeBy(1_000)
        compose.onNodeWithContentDescription("أكثر بدقيقة").performTouchInput { up() }
        compose.mainClock.advanceTimeBy(100)
        assertTrue((session.iqamaRules[Prayer.FAJR] as IqamaRule.MinutesAfterAdhan).minutes in 29..33)
    }
}
