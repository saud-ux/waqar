package com.saudux.waqar.notify

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.saudux.waqar.MainActivity
import com.saudux.waqar.R
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.PrayerMoment
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.core.dayKey
import com.saudux.waqar.core.tr
import com.saudux.waqar.waqar
import java.time.Duration
import java.time.Instant
import kotlin.math.roundToInt

/** What the lock screen's notice says at one moment (D235). */
data class LockNoticeContent(
    val title: String,
    val text: String,
    /** 0 at the last adhan, [LockNotice.PROGRESS_MAX] at the next one. */
    val progress: Int,
    val prayer: PrayerMoment,
    /** When the words change next: the minute ticks over, or the adhan comes. */
    val nextChange: Instant,
    /** Android may hold the alarm back, so the system's own clock counts the time left instead of the words. */
    val countdown: Boolean,
)

/**
 * The next prayer on the lock screen (D235): a quiet notice that stays, with the time left and a bar from the last
 * adhan to the next. It reads the widgets' snapshot only. A plain alarm that never wakes the phone moves it each
 * minute, so with the screen off nothing runs; when the phone wakes the alarm comes at once.
 */
object LockNotice {
    const val CHANNEL = "next.prayer.v1"
    const val TAG = "waqar.lock"
    const val ID = 7
    const val PROGRESS_MAX = 1000

    /** Without the exact-alarm permission Android holds a plain alarm back up to ten minutes. */
    private val INEXACT_STEP: Duration = Duration.ofMinutes(10)

    /** Null without a place or once the stored days run out. */
    fun content(snapshot: WidgetSnapshot?, now: Instant, exact: Boolean = true): LockNoticeContent? {
        val next = snapshot?.next(now) ?: return null
        val zone = snapshot.zone ?: return null
        val left = Duration.between(now, next.time)
        // Counted up, as a countdown does: «بعد دقيقة» until the adhan itself.
        val minutes = (left.toMillis() + 59_999) / 60_000
        val start = snapshot.previous(now)?.time
        val progress = if (start == null) 0 else
            (Duration.between(start, now).toMillis().toDouble() / Duration.between(start, next.time).toMillis() * PROGRESS_MAX).roundToInt().coerceIn(0, PROGRESS_MAX)
        val at = "${next.prayer.title} ${Arabic.time(next.time, zone)}"
        val place = snapshot.city
        return if (exact) LockNoticeContent(
            title = "${next.prayer.title} ${Arabic.relativeTime(minutes * 60)}",
            text = listOfNotNull(at, place).joinToString(" · "),
            progress = progress, prayer = next,
            nextChange = next.time.minus(Duration.ofMinutes(minutes - 1)),
            countdown = false,
        ) else LockNoticeContent(
            title = at,
            text = place ?: tr("الصلاة القادمة"),
            progress = progress, prayer = next,
            nextChange = minOf(next.time, now.plus(INEXACT_STEP)),
            countdown = true,
        )
    }

    /** Android 13 and later show nothing without the permission; before that only the app's own switch in the phone's settings. */
    fun isAllowed(context: Context): Boolean =
        (Build.VERSION.SDK_INT < 33 || ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) &&
            NotificationManagerCompat.from(context).areNotificationsEnabled()

    /** Shows, moves or removes the notice, and sets the one alarm for its next change. Safe on any thread. */
    fun refresh(context: Context, now: Instant = Instant.now()) {
        val app = context.applicationContext
        val prefs = app.waqar.prefs
        createChannel(app)
        val manager = NotificationManagerCompat.from(app)
        val alarms = app.getSystemService(AlarmManager::class.java)
        val tick = broadcast(app, LockNoticeClock.ACTION_TICK, null)
        if (!prefs.lockNotice.value || !isAllowed(app)) {
            manager.cancel(TAG, ID)
            alarms.cancel(tick)
            return
        }
        val exact = Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()
        val hiddenUntil = prefs.lockNoticeHiddenUntil.value.toLongOrNull()?.let(Instant::ofEpochMilli)?.takeIf { it > now }
        val content = if (hiddenUntil == null) content(WidgetSnapshot.parse(prefs.widgetSnapshot.value), now, exact) else null
        if (content == null) manager.cancel(TAG, ID) else manager.notify(TAG, ID, build(app, content, now))
        val at = hiddenUntil ?: content?.nextChange
        if (at == null) { alarms.cancel(tick); return }
        try {
            if (exact) return alarms.setExact(AlarmManager.RTC, at.toEpochMilli(), tick)
        } catch (_: SecurityException) { /* The permission was taken back just now. */ }
        alarms.setWindow(AlarmManager.RTC, at.toEpochMilli(), INEXACT_STEP.toMillis(), tick)
    }

    /** Off, it goes at once, with its alarm. */
    fun turnOff(context: Context) {
        context.waqar.prefs.lockNotice.value = false
        refresh(context)
    }

    fun turnOn(context: Context) {
        context.waqar.prefs.lockNotice.value = true
        context.waqar.prefs.lockNoticeHiddenUntil.value = ""
        refresh(context)
    }

    private fun build(context: Context, content: LockNoticeContent, now: Instant) =
        NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_waqar_arch)
            .setColor(0xFF254D32.toInt())
            .setSubText(tr("الصلاة القادمة"))
            .setContentTitle(content.title)
            .setContentText(content.text)
            .setProgress(PROGRESS_MAX, content.progress, false)
            .setOngoing(true).setOnlyAlertOnce(true).setSilent(true).setLocalOnly(true)
            .setWhen(content.prayer.time.toEpochMilli()).setShowWhen(content.countdown)
            .setUsesChronometer(content.countdown).setChronometerCountDown(content.countdown)
            // Never left behind with old words: at the adhan it goes, and the alarm brings the next prayer.
            .setTimeoutAfter(Duration.between(now, content.prayer.time).toMillis().coerceAtLeast(1_000))
            .setPriority(NotificationCompat.PRIORITY_LOW).setCategory(NotificationCompat.CATEGORY_STATUS)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(PendingIntent.getActivity(context, ID,
                Intent(context, MainActivity::class.java).setAction(MainActivity.ACTION_OPEN_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            .setDeleteIntent(broadcast(context, LockNoticeClock.ACTION_HIDE, content.prayer.time))
            .build()

    private fun createChannel(context: Context) {
        val channel = NotificationChannel(CHANNEL, tr("الصلاة القادمة على شاشة القفل"), NotificationManager.IMPORTANCE_LOW).apply {
            setShowBadge(false)
            setSound(null, null)
            enableVibration(false)
            lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
        }
        context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    private fun broadcast(context: Context, action: String, until: Instant?) = PendingIntent.getBroadcast(
        context, ID, Intent(context, LockNoticeClock::class.java).setAction(action).apply { until?.let { putExtra(LockNoticeClock.UNTIL, it.toEpochMilli()) } },
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /** On the last stored day the app works out the next ones, as the widgets' clock does. */
    internal suspend fun tick(context: Context) {
        val stored = WidgetSnapshot.parse(context.waqar.prefs.widgetSnapshot.value)
        val zone = stored?.zone
        val last = stored?.days?.lastOrNull()
        if (zone != null && last != null && last.localDay <= dayKey(Instant.now(), zone)) context.waqar.session.refreshInBackground()
        refresh(context)
    }
}

/** The lock notice's own alarm, and its swipe: swiped away, it stays away until the adhan it was counting to. */
class LockNoticeClock : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_HIDE -> {
                val until = intent.getLongExtra(UNTIL, 0)
                if (until > System.currentTimeMillis()) context.waqar.prefs.lockNoticeHiddenUntil.value = until.toString()
                LockNotice.refresh(context)
            }
            ACTION_TICK -> runInBackground { LockNotice.tick(context.applicationContext) }
        }
    }

    companion object {
        const val ACTION_TICK = "com.saudux.waqar.LOCK_TICK"
        const val ACTION_HIDE = "com.saudux.waqar.LOCK_HIDE"
        const val UNTIL = "until"
    }
}
