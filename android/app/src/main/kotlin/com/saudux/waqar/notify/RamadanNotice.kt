package com.saudux.waqar.notify

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.saudux.waqar.MainActivity
import com.saudux.waqar.R
import com.saudux.waqar.core.Arabic
import com.saudux.waqar.core.HijriCalendar
import com.saudux.waqar.core.PanelFeatures
import com.saudux.waqar.core.PanelNumbers
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.PrayerDay
import com.saudux.waqar.core.PrayerTimeline
import com.saudux.waqar.core.Ramadan
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.core.allows
import com.saudux.waqar.core.dayKey
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.RemoteConfig
import com.saudux.waqar.waqar
import java.time.Duration
import java.time.Instant
import java.time.ZoneId
import kotlin.math.roundToInt

/** One stretch of a Ramadan day on the lock screen (design 107): the fast, the iftar moment, or the night. */
data class RamadanNoticeContent(
    val kind: Kind,
    val start: Instant,
    val end: Instant,
    /** «الإفطار 5:56 · اليوم 5 من رمضان», or «الفجر 5:14 · اليوم 6 من رمضان» at night; empty at iftar. */
    val line: String,
    /** The app's iftar supplication, in full, at iftar only. */
    val dua: String? = null,
) {
    enum class Kind { FASTING, IFTAR, NIGHT }

    val label: String
        get() = when (kind) {
            Kind.FASTING -> tr("تبقى على الإفطار")
            Kind.NIGHT -> tr("تبقى على أذان الفجر")
            Kind.IFTAR -> tr("حان وقت الإفطار")
        }

    /** 0 at the start of the stretch, [RamadanNotice.PROGRESS_MAX] at its end. */
    fun progress(now: Instant): Int {
        val whole = Duration.between(start, end).toMillis().coerceAtLeast(1)
        return (Duration.between(start, now).toMillis().toDouble() / whole * RamadanNotice.PROGRESS_MAX).roundToInt()
            .coerceIn(0, RamadanNotice.PROGRESS_MAX)
    }
}

/**
 * Design 107 ٣ «الرقم الكبير» (owner, 2026-12-23): the Ramadan countdown on the lock screen, a quiet notice that stays
 * all day in Ramadan. While fasting the big count runs to Maghrib over a thin gold line from Fajr; at Maghrib
 * «حان وقت الإفطار» with the iftar supplication for about twenty minutes; then the count runs to Fajr over a blue line.
 * The count is the system's own chronometer; a plain alarm that never wakes the phone moves the line every few
 * minutes and brings the next stretch, as [LockNotice] does. It reads the widgets' snapshot only.
 */
object RamadanNotice {
    const val CHANNEL = "ramadan.countdown.v1"
    const val TAG = "waqar.ramadan"
    const val ID = 8
    const val PROGRESS_MAX = 1000

    /** How long «حان وقت الإفطار» stays after the Maghrib adhan. */
    val IFTAR_MOMENT: Duration get() = Duration.ofMinutes(PanelNumbers.of(PanelNumbers.Number.IFTAR_MINUTES).toLong())

    /** The line moves this often while the phone is awake. */
    private val STEP: Duration = Duration.ofMinutes(5)

    /** Without the exact-alarm permission Android holds a plain alarm back up to ten minutes. */
    private val INEXACT_STEP: Duration = Duration.ofMinutes(10)

    private const val NAVY = 0xFF0B1129.toInt()

    private fun days(snapshot: WidgetSnapshot): List<PrayerDay> {
        val zoneId = snapshot.zoneId ?: return emptyList()
        return snapshot.days.mapNotNull { d ->
            PrayerDay.of(d.localDay, zoneId, snapshot.city, d.times.mapValues { Instant.ofEpochMilli(it.value) }, d.sunrise?.let(Instant::ofEpochMilli))
        }
    }

    /** «الإفطار 5:56 · اليوم 5 من رمضان» */
    private fun line(name: String, at: Instant, day: Int, zone: ZoneId) = "$name ${Arabic.clock(at, zone)} · ${tr("اليوم {} من رمضان", day)}"

    /** The Ramadan day of the fast that starts at [fajr], or null outside Ramadan. */
    private fun ramadanDay(fajr: Instant, zone: ZoneId): Int? = HijriCalendar.today(fajr, zone).takeIf { it.month == 9 }?.day

    /**
     * The stretch of the day at [now], from the stored times and [Ramadan]'s phase. Null outside Ramadan (a stretch
     * belongs to the fast of its Fajr), without a place, or once the stored days run out. [dua] is read at iftar only.
     */
    fun content(snapshot: WidgetSnapshot?, now: Instant, dua: () -> String? = { null }): RamadanNoticeContent? {
        val zone = snapshot?.zone ?: return null
        val days = days(snapshot)
        val phase = Ramadan.phase(now, days) ?: return null
        val today = PrayerTimeline.today(days, now) ?: return null
        val fajr = today.time(Prayer.FAJR)
        val maghrib = today.time(Prayer.MAGHRIB)
        fun fast() = ramadanDay(fajr, zone)?.let { RamadanNoticeContent(RamadanNoticeContent.Kind.FASTING, fajr, maghrib, line(tr("الإفطار"), maghrib, it, zone)) }
        fun night(from: Instant, to: Instant) = ramadanDay(to, zone)?.let { RamadanNoticeContent(RamadanNoticeContent.Kind.NIGHT, from, to, line(Prayer.FAJR.title, to, it, zone)) }
        return when (phase.kind) {
            // The night began at yesterday's Maghrib (the stored days start today).
            Ramadan.Kind.SUHOOR -> night(days.firstOrNull { it.date == today.date.minusDays(1) }?.time(Prayer.MAGHRIB) ?: maghrib.minus(Duration.ofDays(1)), fajr)
            Ramadan.Kind.FASTING -> fast()
            Ramadan.Kind.AFTER_IFTAR ->
                if (now < maghrib.plus(IFTAR_MOMENT)) ramadanDay(fajr, zone)?.let {
                    RamadanNoticeContent(RamadanNoticeContent.Kind.IFTAR, maghrib, maghrib.plus(IFTAR_MOMENT), "", dua())
                } else night(maghrib, phase.target)
        }
    }

    /** Outside Ramadan: the next Fajr or Maghrib in the stored days from which there is something to show. */
    private fun nextStart(snapshot: WidgetSnapshot?, now: Instant): Instant? {
        snapshot ?: return null
        return days(snapshot).flatMap { listOf(it.time(Prayer.FAJR), it.time(Prayer.MAGHRIB)) }
            .filter { it > now }.sorted()
            .firstOrNull { content(snapshot, it.plusSeconds(1)) != null }
    }

    /** Shows, moves or removes the notice, and sets the one alarm for its next change. Safe on any thread. */
    fun refresh(context: Context, now: Instant = Instant.now()) {
        val app = context.applicationContext
        val prefs = app.waqar.prefs
        val manager = NotificationManagerCompat.from(app)
        val alarms = app.getSystemService(AlarmManager::class.java)
        val tick = broadcast(app, RamadanNoticeClock.ACTION_TICK, null)
        if (!prefs.ramadanNotice.value || !RemoteConfig.config.allows(PanelFeatures.RAMADAN) || !LockNotice.isAllowed(app)) {
            manager.cancel(TAG, ID)
            alarms.cancel(tick)
            return
        }
        val snapshot = WidgetSnapshot.parse(prefs.widgetSnapshot.value)
        val hiddenUntil = prefs.ramadanNoticeHiddenUntil.value.toLongOrNull()?.let(Instant::ofEpochMilli)?.takeIf { it > now }
        val content = if (hiddenUntil == null) content(snapshot, now) { Ramadan.iftarDua(app.waqar.library.adhkar) } else null
        if (content == null) manager.cancel(TAG, ID) else {
            createChannel(app)
            manager.notify(TAG, ID, build(app, content, now))
        }
        val exact = Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()
        val at = hiddenUntil ?: content?.let { minOf(it.end, now.plus(if (exact) STEP else INEXACT_STEP)) } ?: nextStart(snapshot, now)
        if (at == null) { alarms.cancel(tick); return }
        try {
            if (exact) return alarms.setExact(AlarmManager.RTC, at.toEpochMilli(), tick)
        } catch (_: SecurityException) { /* The permission was taken back just now. */ }
        alarms.setWindow(AlarmManager.RTC, at.toEpochMilli(), INEXACT_STEP.toMillis(), tick)
    }

    /** Off, it goes at once, with its alarm. */
    fun turnOff(context: Context) {
        context.waqar.prefs.ramadanNotice.value = false
        refresh(context)
    }

    fun turnOn(context: Context) {
        context.waqar.prefs.ramadanNotice.value = true
        context.waqar.prefs.ramadanNoticeHiddenUntil.value = ""
        refresh(context)
    }

    private fun build(context: Context, content: RamadanNoticeContent, now: Instant): Notification =
        NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_waqar_arch)
            .setColor(NAVY)
            .setSubText(tr("رمضان"))
            .setContentTitle(content.label)
            .setContentText(if (content.kind == RamadanNoticeContent.Kind.IFTAR) content.dua.orEmpty() else content.line)
            .setCustomContentView(card(context, content, now, big = false))
            .setCustomBigContentView(card(context, content, now, big = true))
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .setOngoing(true).setOnlyAlertOnce(true).setSilent(true).setLocalOnly(true).setShowWhen(false)
            // Never left behind with an old count: at the stretch's end it goes, and the alarm brings the next one.
            .setTimeoutAfter(Duration.between(now, content.end).toMillis().coerceAtLeast(1_000))
            .setPriority(NotificationCompat.PRIORITY_LOW).setCategory(NotificationCompat.CATEGORY_STATUS)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(PendingIntent.getActivity(context, ID,
                Intent(context, MainActivity::class.java).setAction(MainActivity.ACTION_OPEN_HOME).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            .setDeleteIntent(broadcast(context, RamadanNoticeClock.ACTION_HIDE, content.end))
            .build()

    /**
     * The card of «٣ الرقم الكبير», also for screenshot tests: the label, the big count, the thin line and the line
     * under it, centred; or the crescent with «حان وقت الإفطار» and the supplication. Folded, the card keeps the
     * label and the count (or only the title at iftar), so the supplication is never cut.
     */
    fun card(context: Context, content: RamadanNoticeContent, now: Instant, big: Boolean): RemoteViews =
        RemoteViews(context.packageName, if (big) R.layout.ramadan_notice else R.layout.ramadan_notice_small).apply {
            val iftar = content.kind == RamadanNoticeContent.Kind.IFTAR
            setViewVisibility(R.id.ramadan_count_box, if (iftar) View.GONE else View.VISIBLE)
            setViewVisibility(R.id.ramadan_iftar_box, if (iftar) View.VISIBLE else View.GONE)
            if (iftar) {
                setTextViewText(R.id.ramadan_iftar_title, content.label)
                if (big) {
                    val dua = content.dua
                    setViewVisibility(R.id.ramadan_dua, if (dua.isNullOrEmpty()) View.GONE else View.VISIBLE)
                    setTextViewText(R.id.ramadan_dua, dua.orEmpty())
                }
                return@apply
            }
            setTextViewText(R.id.ramadan_label, content.label)
            val left = Duration.between(now, content.end).toMillis().coerceAtLeast(0)
            setChronometer(R.id.ramadan_count, SystemClock.elapsedRealtime() + left, null, true)
            setChronometerCountDown(R.id.ramadan_count, true)
            if (big) {
                val night = content.kind == RamadanNoticeContent.Kind.NIGHT
                setViewVisibility(R.id.ramadan_line_day, if (night) View.GONE else View.VISIBLE)
                setViewVisibility(R.id.ramadan_line_night, if (night) View.VISIBLE else View.GONE)
                setProgressBar(if (night) R.id.ramadan_line_night else R.id.ramadan_line_day, PROGRESS_MAX, content.progress(now), false)
                setTextViewText(R.id.ramadan_line, content.line)
            }
        }

    private fun createChannel(context: Context) {
        val channel = NotificationChannel(CHANNEL, tr("عدّاد الإفطار على شاشة القفل"), NotificationManager.IMPORTANCE_LOW).apply {
            setShowBadge(false)
            setSound(null, null)
            enableVibration(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    private fun broadcast(context: Context, action: String, until: Instant?) = PendingIntent.getBroadcast(
        context, ID, Intent(context, RamadanNoticeClock::class.java).setAction(action).apply { until?.let { putExtra(RamadanNoticeClock.UNTIL, it.toEpochMilli()) } },
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    /** On the last stored day the app works out the next ones, as the lock notice's clock does. */
    internal suspend fun tick(context: Context) {
        val stored = WidgetSnapshot.parse(context.waqar.prefs.widgetSnapshot.value)
        val zone = stored?.zone
        val last = stored?.days?.lastOrNull()
        if (zone != null && last != null && last.localDay <= dayKey(Instant.now(), zone)) context.waqar.session.refreshInBackground()
        refresh(context)
    }
}

/** The Ramadan notice's own alarm, and its swipe: swiped away, it stays away until the stretch it was counting ends. */
class RamadanNoticeClock : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_HIDE -> {
                val until = intent.getLongExtra(UNTIL, 0)
                if (until > System.currentTimeMillis()) context.waqar.prefs.ramadanNoticeHiddenUntil.value = until.toString()
                RamadanNotice.refresh(context)
            }
            ACTION_TICK -> runInBackground { RamadanNotice.tick(context.applicationContext) }
        }
    }

    companion object {
        const val ACTION_TICK = "com.saudux.waqar.RAMADAN_TICK"
        const val ACTION_HIDE = "com.saudux.waqar.RAMADAN_HIDE"
        const val UNTIL = "until"
    }
}
