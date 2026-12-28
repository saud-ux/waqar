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
import androidx.core.content.FileProvider
import com.saudux.waqar.MainActivity
import com.saudux.waqar.R
import com.saudux.waqar.core.NameReminder
import com.saudux.waqar.core.NoticeKind
import com.saudux.waqar.core.NoticePlanner
import com.saudux.waqar.core.PanelCustomReminders
import com.saudux.waqar.core.PlannedCustomNotice
import com.saudux.waqar.core.PlannedNotice
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.tr
import com.saudux.waqar.data.AdhanSounds
import com.saudux.waqar.data.PanelSettings
import com.saudux.waqar.data.Prefs
import com.saudux.waqar.data.ReminderOptions
import com.saudux.waqar.data.decode
import com.saudux.waqar.waqar
import java.io.File
import java.time.Duration
import java.time.Instant
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

/** The adhan notice's sound (D60): the same short clips as the iPhone. */
enum class AdhanSound(val id: String, private val arabic: String, private val about: String, @RawRes val clip: Int?, val seconds: Double) {
    FIRST("first", "الأذان الأول", "مقطع من أول الأذان، نحو 24 ثانية", R.raw.waqar_adhan, 24.3),
    SECOND("second", "الأذان الثاني", "مقطع من أول الأذان، نحو 21 ثانية", R.raw.waqar_adhan_2, 20.75),
    SYSTEM("system", "صوت تنبيه النظام", "بدون أذان", null, 0.0);

    val title get() = tr(arabic)
    val detail get() = tr(about)

    companion object { fun of(id: String): AdhanSound = entries.firstOrNull { it.id == id } ?: FIRST }
}

/**
 * One sound in the list the person chooses from (D242): one of the app's own [AdhanSound]s, or a muezzin the
 * owner added on the panel, downloaded to [file]. The list itself is [AdhanSounds.list].
 */
data class AdhanOption(
    val id: String,
    /** The panel's name; null keeps the app's own. */
    private val name: String?,
    val builtIn: AdhanSound?,
    val file: File?,
    val seconds: Double,
) {
    val title: String get() = name?.let { tr(it) } ?: builtIn?.title.orEmpty()
    /** The system sound has nothing to play in the app. */
    val hasClip: Boolean get() = file != null || builtIn?.clip != null

    companion object {
        fun of(sound: AdhanSound, name: String? = null) = AdhanOption(sound.id, name, sound, null, sound.seconds)
    }
}

/** On Android the sound belongs to the channel, so each sound has its own. */
enum class NoticeChannel(val id: String, private val arabic: String, @RawRes val clip: Int?) {
    ADHAN_FIRST("adhan.first.v1", "الأذان (الأذان الأول)", R.raw.waqar_adhan),
    ADHAN_SECOND("adhan.second.v1", "الأذان (الأذان الثاني)", R.raw.waqar_adhan_2),
    /** The recording by the imam of the owner's mosque (D170). */
    BEFORE_FAJR("before.fajr.v1", "قبل أذان الفجر", R.raw.waqar_fajr_alert),
    REMINDERS("reminders.v1", "التذكيرات", null),
    REPLIES("replies.v1", "رد فريق وقار", null);

    val title get() = tr(arabic)

    companion object {
        /** D242: each sound from the panel has its own channel, named after its file. */
        const val REMOTE_PREFIX = "adhan.remote."
        fun remoteId(file: File) = REMOTE_PREFIX + file.name.removeSuffix(".wav")

        /** The channel a notice goes to; a sound from the panel has its own for the adhan. */
        fun idOf(kind: NoticeKind, prayer: Prayer?, sound: AdhanOption): String {
            val file = sound.file
            return if (kind == NoticeKind.ADHAN && file != null) remoteId(file) else of(kind, prayer, sound.builtIn ?: AdhanSound.FIRST).id
        }

        fun of(kind: NoticeKind, prayer: Prayer?, sound: AdhanSound): NoticeChannel = when {
            kind == NoticeKind.ADHAN && sound == AdhanSound.FIRST -> ADHAN_FIRST
            kind == NoticeKind.ADHAN && sound == AdhanSound.SECOND -> ADHAN_SECOND
            kind == NoticeKind.BEFORE_PRAYER && prayer == Prayer.FAJR -> BEFORE_FAJR
            else -> REMINDERS
        }

        /** The app's own channels, then one for each sound from the panel on the phone; those of removed sounds go (D242). */
        fun createAll(context: Context) {
            val audio = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
            val manager = context.getSystemService(NotificationManager::class.java)
            manager.createNotificationChannels(entries.map { channel ->
                NotificationChannel(channel.id, channel.title, NotificationManager.IMPORTANCE_HIGH).apply {
                    enableVibration(true)
                    channel.clip?.let { setSound(Uri.parse("android.resource://${context.packageName}/raw/${context.resources.getResourceEntryName(it)}"), audio) }
                }
            })
            val remote = AdhanSounds.list.mapNotNull { sound ->
                val file = sound.file ?: return@mapNotNull null
                NotificationChannel(remoteId(file), tr("الأذان ({})", sound.title), NotificationManager.IMPORTANCE_HIGH).apply {
                    enableVibration(true)
                    readableSound(context, file)?.let { setSound(it, audio) }
                }
            }
            if (remote.isNotEmpty()) manager.createNotificationChannels(remote)
            val keep = remote.map { it.id }.toSet()
            manager.notificationChannels.filter { it.id.startsWith(REMOTE_PREFIX) && it.id !in keep }.forEach { manager.deleteNotificationChannel(it.id) }
        }

        /** True while Android still has this channel; a removed sound's channel is deleted. */
        fun exists(context: Context, id: String): Boolean =
            context.getSystemService(NotificationManager::class.java).getNotificationChannel(id) != null

        /**
         * The sound plays in Android's own process, which cannot open the app's files: it is given this one file
         * through the app's FileProvider (res/xml/shared_cards.xml), and nothing else.
         */
        private fun readableSound(context: Context, file: File): Uri? = runCatching {
            FileProvider.getUriForFile(context, context.packageName + ".shared", file).also { uri ->
                // Android grants it again for each notice; this covers the phones that play it from System UI directly.
                runCatching { context.grantUriPermission("com.android.systemui", uri, Intent.FLAG_GRANT_READ_URI_PERMISSION) }
            }
        }.getOrNull()
    }
}

/** Owns every WAQAR alarm. The ids it set are remembered, so a new plan always removes the old one first. */
class NoticeScheduler(private val context: Context, private val prefs: Prefs) {
    private val alarms = context.getSystemService(AlarmManager::class.java)

    val isAllowed: Boolean get() = NotificationManagerCompat.from(context).areNotificationsEnabled()
    val canBeExact: Boolean get() = Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()

    fun replace(plan: List<PlannedNotice>, sound: AdhanSound) { replace(plan, AdhanOption.of(sound)) }

    /** D243: [custom] are the panel's own reminders, with the system sound. */
    fun replace(plan: List<PlannedNotice>, sound: AdhanOption, custom: List<PlannedCustomNotice> = emptyList()) {
        val now = Instant.now()
        val coming = plan.filter { it.date > now }
        val customComing = custom.filter { it.date > now }
        // Android may hold an alarm back, so one whose time has passed can still be on its way: it is left alone.
        prefs.scheduledIds.value.split(',').filter { it.isNotEmpty() }.forEach { entry ->
            val time = entry.substringAfter('@').toLongOrNull() ?: Long.MAX_VALUE
            if (time > now.toEpochMilli()) alarms.cancel(pending(Intent(context, NoticeReceiver::class.java).setAction(entry.substringBefore('@'))))
        }
        // Written before the alarms, so a stop halfway never leaves one that cannot be cancelled.
        prefs.scheduledIds.value = (coming.map { it.id to it.date } + customComing.map { it.id to it.date })
            .joinToString(",") { (id, date) -> "$id@${date.toEpochMilli()}" }
        val options = prefs.reminderOptions.decode(ReminderOptions.serializer()) ?: ReminderOptions()
        coming.forEach { notice ->
            set(notice.date, Intent(context, NoticeReceiver::class.java).setAction(notice.id)
                .putExtra(NoticeReceiver.TITLE, notice.title).putExtra(NoticeReceiver.BODY, notice.body)
                .putExtra(NoticeReceiver.KIND, notice.kind.id).putExtra(NoticeReceiver.TIME, notice.date.toEpochMilli())
                .putExtra(NoticeReceiver.UNTIL, notice.date.plus(usefulFor(notice, options)).toEpochMilli())
                .putExtra(NoticeReceiver.CHANNEL, NoticeChannel.idOf(notice.kind, notice.prayer, sound)))
        }
        customComing.forEach { notice ->
            set(notice.date, Intent(context, NoticeReceiver::class.java).setAction(notice.id)
                .putExtra(NoticeReceiver.TITLE, notice.title).putExtra(NoticeReceiver.BODY, notice.body)
                .putExtra(NoticeReceiver.KIND, NoticeReceiver.CUSTOM).putExtra(NoticeReceiver.TIME, notice.date.toEpochMilli())
                .putExtra(NoticeReceiver.UNTIL, notice.date.plus(Duration.ofMinutes(65)).toEpochMilli())
                .putExtra(NoticeReceiver.CHANNEL, NoticeChannel.REMINDERS.id))
        }
        keepGoing(now, coming.isEmpty() && customComing.isEmpty(), customComing.isNotEmpty())
    }

    /** How late a notice may still come. Without the exact-alarm permission Android may take up to an hour. */
    private fun usefulFor(notice: PlannedNotice, options: ReminderOptions): Duration = Duration.ofMinutes(when (notice.kind) {
        NoticeKind.BEFORE_PRAYER -> notice.prayer?.let(options::minutesBefore) ?: 0
        NoticeKind.IQAMA -> 20
        else -> 65
    }.toLong())

    /**
     * Every notice plans the next ones, but two cases would end that for good: no notice in the coming
     * days (only «يوم الجمعة» is on), and the exact-alarm permission taken back, when Android deletes the
     * exact alarms and tells no one. One silent wake-up a day after the last plan covers both.
     */
    private fun keepGoing(now: Instant, nothingPlanned: Boolean, hasCustom: Boolean = false) {
        val wake = pending(Intent(context, ReplanReceiver::class.java).setAction(ReplanReceiver.ACTION_WAKE))
        val wanted = isAllowed && (prefs.enabledKinds.value.ifEmpty { "none" } != "none" || hasCustom)
        if (wanted && (nothingPlanned || canBeExact)) alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, now.plus(Duration.ofDays(1)).toEpochMilli(), wake)
        else alarms.cancel(wake)
    }

    private fun pending(intent: Intent) =
        PendingIntent.getBroadcast(context, 0, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    private fun set(at: Instant, intent: Intent) {
        try {
            if (canBeExact) return alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at.toEpochMilli(), pending(intent))
        } catch (_: SecurityException) { /* The permission was taken back just now. */ }
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at.toEpochMilli(), pending(intent))
    }
}

/** Shows one notice, then plans the following days, so reminders go on even when the app is not opened. */
class NoticeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.action ?: return
        // An old adhan would only mislead.
        if (System.currentTimeMillis() < intent.getLongExtra(UNTIL, 0)) show(context, id, intent)
        runInBackground { context.waqar.session.refreshInBackground() }
    }

    private fun show(context: Context, id: String, intent: Intent) {
        if (Build.VERSION.SDK_INT >= 33 &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
        // D243: one of the panel's own reminders has no kind of the app's.
        val custom = intent.getStringExtra(KIND) == CUSTOM
        val kind = if (custom) null else (intent.getStringExtra(KIND)?.let(NoticeKind::fromId) ?: return)
        // Turned off while Android was holding the alarm back.
        if (kind != null && kind.id !in context.waqar.prefs.enabledKinds.value.split(',')) return
        if (custom && !customStillOn(context, id)) return
        val body = if (kind == NoticeKind.BEFORE_PRAYER) minutesLeft(intent.getLongExtra(UNTIL, 0)) else intent.getStringExtra(BODY)
        // D242: the panel removed the chosen muezzin after this alarm was set: the app's first adhan.
        val channel = intent.getStringExtra(CHANNEL)?.let { id ->
            if (id.startsWith(NoticeChannel.REMOTE_PREFIX) && !NoticeChannel.exists(context, id)) NoticeChannel.ADHAN_FIRST.id else id
        } ?: NoticeChannel.REMINDERS.id
        val notice = NotificationCompat.Builder(context, channel)
            .setSmallIcon(R.drawable.ic_notice)
            .setContentTitle(intent.getStringExtra(TITLE)).setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setContentIntent(open(context, id, if (custom && PanelCustomReminders.reminderId(id) == NameReminder.ID) MainActivity.ACTION_OPEN_NAME else null)).setAutoCancel(true)
            .setWhen(intent.getLongExtra(TIME, 0)).setShowWhen(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH).setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
        if (kind == NoticeKind.FRIDAY) {
            notice.addAction(0, tr("شارك بطاقة الجمعة"), open(context, id, MainActivity.ACTION_SHARE_FRIDAY))
            notice.addAction(0, tr("افتح سورة الكهف"), open(context, id, MainActivity.ACTION_OPEN_KAHF))
        }
        NotificationManagerCompat.from(context).notify(id, 1, notice.build())
    }

    /** The planner's own sentence, with the minutes that are really left when the alarm came late. */
    private fun minutesLeft(adhan: Long): String {
        val minutes = ((adhan - System.currentTimeMillis() + 59_999) / 60_000).toInt()
        // D243: in the panel's words when it has them.
        return NoticePlanner.minutesLeft(minutes, PanelSettings.reminders[NoticeKind.BEFORE_PRAYER])
    }

    /** D243: removed or turned off on the panel, or switched off on this phone, while Android held the alarm. */
    private fun customStillOn(context: Context, id: String): Boolean {
        val reminder = PanelCustomReminders.reminderId(id) ?: return false
        if (reminder == NameReminder.ID) return context.waqar.prefs.nameReminder.value && context.waqar.library.names != null
        if (reminder in context.waqar.prefs.customRemindersOff.value.split(',')) return false
        return PanelSettings.customReminders.any { it.id == reminder && it.active }
    }

    /** Android closes a notice when it is tapped, but not when one of its buttons is; the activity closes it by [id]. */
    private fun open(context: Context, id: String, action: String?) = PendingIntent.getActivity(
        context, 0,
        Intent(context, MainActivity::class.java).setAction(action ?: Intent.ACTION_MAIN).putExtra(MainActivity.NOTICE, id).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )

    companion object {
        const val TITLE = "title"
        const val BODY = "body"
        const val KIND = "kind"
        const val TIME = "time"
        /** After this moment the notice is no longer shown; for «قبل الصلاة» it is the adhan. */
        const val UNTIL = "until"
        const val CHANNEL = "channel"
        /** D243: [KIND] of the panel's own reminders. */
        const val CUSTOM = "custom"
    }
}

/** Android forgets alarms at a restart or an update, and a new clock or zone makes them wrong. */
class ReplanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action in actions) runInBackground { context.waqar.session.refreshInBackground() }
    }

    companion object {
        const val ACTION_WAKE = "com.saudux.waqar.WAKE"
        private val actions = setOf(ACTION_WAKE, Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED, Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED, AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED)
    }
}

/** Keeps the process alive until [work] ends; Android allows a receiver about ten seconds. */
internal fun BroadcastReceiver.runInBackground(work: suspend () -> Unit) {
    val result = goAsync()
    CoroutineScope(Dispatchers.Default).launch { try { work() } finally { result.finish() } }
}
