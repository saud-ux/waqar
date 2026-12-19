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
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import androidx.annotation.RawRes
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import com.saudux.waqar.MainActivity
import com.saudux.waqar.R
import com.saudux.waqar.core.NoticeKind
import com.saudux.waqar.core.PlannedNotice
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.data.Prefs
import com.saudux.waqar.waqar
import java.time.Duration
import java.time.Instant
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

/** The adhan notice's sound (D60): the same short clips as the iPhone. */
enum class AdhanSound(val id: String, val arabicName: String, val detail: String, @RawRes val clip: Int?, val seconds: Double) {
    FIRST("first", "الأذان الأول", "مقطع من أول الأذان، نحو 24 ثانية", R.raw.waqar_adhan, 24.3),
    SECOND("second", "الأذان الثاني", "مقطع من أول الأذان، نحو 21 ثانية", R.raw.waqar_adhan_2, 20.75),
    SYSTEM("system", "صوت تنبيه النظام", "بدون أذان", null, 0.0);

    companion object { fun of(id: String): AdhanSound = entries.firstOrNull { it.id == id } ?: FIRST }
}

/** On Android the sound belongs to the channel, so each sound has its own. */
enum class NoticeChannel(val id: String, val title: String, @RawRes val clip: Int?) {
    ADHAN_FIRST("adhan.first.v1", "الأذان (الأذان الأول)", R.raw.waqar_adhan),
    ADHAN_SECOND("adhan.second.v1", "الأذان (الأذان الثاني)", R.raw.waqar_adhan_2),
    /** The recording by the imam of the owner's mosque (D170). */
    BEFORE_FAJR("before.fajr.v1", "قبل أذان الفجر", R.raw.waqar_fajr_alert),
    REMINDERS("reminders.v1", "التذكيرات", null),
    REPLIES("replies.v1", "رد فريق وقار", null);

    companion object {
        fun of(kind: NoticeKind, prayer: Prayer?, sound: AdhanSound): NoticeChannel = when {
            kind == NoticeKind.ADHAN && sound == AdhanSound.FIRST -> ADHAN_FIRST
            kind == NoticeKind.ADHAN && sound == AdhanSound.SECOND -> ADHAN_SECOND
            kind == NoticeKind.BEFORE_PRAYER && prayer == Prayer.FAJR -> BEFORE_FAJR
            else -> REMINDERS
        }

        fun createAll(context: Context) {
            val audio = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
            context.getSystemService(NotificationManager::class.java).createNotificationChannels(entries.map { channel ->
                NotificationChannel(channel.id, channel.title, NotificationManager.IMPORTANCE_HIGH).apply {
                    channel.clip?.let { setSound(Uri.parse("android.resource://${context.packageName}/raw/${context.resources.getResourceEntryName(it)}"), audio) }
                }
            })
        }
    }
}

/** Owns every WAQAR alarm. The ids it set are remembered, so a new plan always removes the old one first. */
class NoticeScheduler(private val context: Context, private val prefs: Prefs) {
    private val alarms = context.getSystemService(AlarmManager::class.java)

    val isAllowed: Boolean get() = NotificationManagerCompat.from(context).areNotificationsEnabled()
    val canBeExact: Boolean get() = Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()

    fun replace(plan: List<PlannedNotice>, sound: AdhanSound) {
        prefs.scheduledIds.value.split(',').filter { it.isNotEmpty() }.forEach { alarms.cancel(pending(Intent(context, NoticeReceiver::class.java).setAction(it))) }
        // Written before the alarms, so a stop halfway never leaves one that cannot be cancelled.
        prefs.scheduledIds.value = plan.joinToString(",") { it.id }
        plan.forEach { notice ->
            set(notice.date, Intent(context, NoticeReceiver::class.java).setAction(notice.id)
                .putExtra(NoticeReceiver.TITLE, notice.title).putExtra(NoticeReceiver.BODY, notice.body)
                .putExtra(NoticeReceiver.KIND, notice.kind.id).putExtra(NoticeReceiver.TIME, notice.date.toEpochMilli())
                .putExtra(NoticeReceiver.CHANNEL, NoticeChannel.of(notice.kind, notice.prayer, sound).id))
        }
    }

    private fun pending(intent: Intent) =
        PendingIntent.getBroadcast(context, 0, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    /** Without the exact-alarm permission Android chooses a moment close to the time. */
    private fun set(at: Instant, intent: Intent) {
        if (canBeExact) alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at.toEpochMilli(), pending(intent))
        else alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at.toEpochMilli(), pending(intent))
    }
}

/** Shows one notice, then plans the following days, so reminders go on even when the app is not opened. */
class NoticeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.action ?: return
        val time = intent.getLongExtra(TIME, 0)
        // After a long time switched off, an old adhan would only mislead.
        if (Duration.between(Instant.ofEpochMilli(time), Instant.now()) <= Duration.ofMinutes(20)) show(context, id, intent)
        runInBackground { context.waqar.session.refreshInBackground() }
    }

    private fun show(context: Context, id: String, intent: Intent) {
        if (Build.VERSION.SDK_INT >= 33 &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
        val kind = intent.getStringExtra(KIND)?.let(NoticeKind::fromId) ?: return
        val notice = NotificationCompat.Builder(context, intent.getStringExtra(CHANNEL) ?: NoticeChannel.REMINDERS.id)
            .setSmallIcon(R.drawable.ic_notice)
            .setContentTitle(intent.getStringExtra(TITLE)).setContentText(intent.getStringExtra(BODY))
            .setStyle(NotificationCompat.BigTextStyle().bigText(intent.getStringExtra(BODY)))
            .setContentIntent(open(context, null)).setAutoCancel(true)
            .setWhen(intent.getLongExtra(TIME, 0)).setShowWhen(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH).setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
        if (kind == NoticeKind.FRIDAY) {
            notice.addAction(0, "شارك بطاقة الجمعة", open(context, MainActivity.ACTION_SHARE_FRIDAY))
            notice.addAction(0, "افتح سورة الكهف", open(context, MainActivity.ACTION_OPEN_KAHF))
        }
        NotificationManagerCompat.from(context).notify(id, 1, notice.build())
    }

    private fun open(context: Context, action: String?) = PendingIntent.getActivity(
        context, 0, Intent(context, MainActivity::class.java).setAction(action ?: Intent.ACTION_MAIN).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    companion object {
        const val TITLE = "title"
        const val BODY = "body"
        const val KIND = "kind"
        const val TIME = "time"
        const val CHANNEL = "channel"
    }
}

/** Android forgets alarms at a restart or an update, and a new clock or zone makes them wrong. */
class ReplanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action in actions) runInBackground { context.waqar.session.refreshInBackground() }
    }

    private companion object {
        val actions = setOf(Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED, Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED, AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED)
    }
}

/** Keeps the process alive until [work] ends; Android allows a receiver about ten seconds. */
internal fun BroadcastReceiver.runInBackground(work: suspend () -> Unit) {
    val result = goAsync()
    CoroutineScope(Dispatchers.Default).launch { try { work() } finally { result.finish() } }
}
