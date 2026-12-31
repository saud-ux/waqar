package com.saudux.waqar.widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetManager
import androidx.glance.appwidget.GlanceAppWidgetReceiver
import com.saudux.waqar.core.Reciter
import com.saudux.waqar.core.WidgetAdhkarCount
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.core.dayKey
import com.saudux.waqar.notify.runInBackground
import com.saudux.waqar.waqar
import java.time.Instant
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Keeps the placed widgets right. They read `prefs.widgetSnapshot` only, never the Quran database or the location. */
object Widgets {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    /** The moment the widgets show. A widget that is already being drawn follows it too. */
    internal var now by mutableStateOf(Instant.now())

    private val receivers = mapOf(
        WidgetKind.NEXT_PRAYER to NextPrayerWidget::class, WidgetKind.RESUME_QURAN to ResumeQuranWidget::class,
        WidgetKind.ADHKAR to AdhkarWidget::class, WidgetKind.QIBLA to QiblaWidget::class, WidgetKind.PRAYER_TIMES to PrayerTimesWidget::class,
        WidgetKind.DAILY_WIRD to DailyWirdWidget::class, WidgetKind.DAILY_SUMMARY to DailySummaryWidget::class,
        WidgetKind.DAILY_DUA to DailyDuaWidget::class, WidgetKind.PRAYER_RING to PrayerRingWidget::class,
        WidgetKind.HIJRI_DATE to HijriDateWidget::class, WidgetKind.KHATMA to KhatmaWidget::class,
        WidgetKind.DAILY_VERSE to DailyVerseWidget::class, WidgetKind.APPROVED_PRAYER to ApprovedPrayerWidget::class,
        WidgetKind.PRAYER_LIST to PrayerListWidget::class, WidgetKind.ADHKAR_COUNT to AdhkarCountWidget::class,
        WidgetKind.ADHKAR_COUNT_MEDIUM to AdhkarCountMediumWidget::class, WidgetKind.LISTENING to ListeningWidget::class,
        WidgetKind.LISTENING_SMALL to ListeningSmallWidget::class, WidgetKind.PANEL to FromWaqarWidget::class,
        WidgetKind.PRAYER_TIDY to PrayerTidyWidget::class, WidgetKind.PRAYER_COUNT to PrayerCountWidget::class,
        WidgetKind.NAME_DAY to NameOfDayWidget::class, WidgetKind.HADITH_DAY to HadithOfDayWidget::class,
    )

    /** A widget that is being removed still has its id for a moment, but nothing else. */
    private fun placed(context: Context): List<Pair<WidgetKind, Int>> {
        val manager = AppWidgetManager.getInstance(context) ?: return emptyList()
        return WidgetKind.entries.flatMap { kind ->
            manager.getAppWidgetIds(ComponentName(context, receivers.getValue(kind).java)).filter { manager.getAppWidgetInfo(it) != null }.map { kind to it }
        }
    }

    /** The session calls this after it saves a new snapshot in `prefs.widgetSnapshot`, and at each prayer time. */
    fun refresh(context: Context) {
        val app = context.applicationContext
        scope.launch { refreshNow(app) }
    }

    internal suspend fun refreshNow(context: Context) {
        now = Instant.now()
        schedule(context)
        val manager = GlanceAppWidgetManager(context)
        for ((kind, id) in placed(context)) HomeWidget(kind).update(context, manager.getGlanceIdBy(id))
    }

    /** Draws only [kinds] again, after a tap on one of them or a change of the recitation. */
    private suspend fun refreshKinds(context: Context, kinds: Set<WidgetKind>) {
        now = Instant.now()
        val manager = GlanceAppWidgetManager(context)
        for ((kind, id) in placed(context)) if (kind in kinds) HomeWidget(kind).update(context, manager.getGlanceIdBy(id))
    }

    /** D260: a kind's look was changed in «الويدجت»; only its widgets are drawn again. */
    fun restyled(context: Context, kind: WidgetKind) {
        val app = context.applicationContext
        scope.launch { refreshKinds(app, setOf(kind)) }
    }

    /**
     * D268, D293: «اسم اليوم» and «حديث اليوم» are in the phone's list of widgets only while they are shown (their review, or
     * the panel). [mayHide] is for a fresh answer from the panel: taking a widget out of the list also takes it off the Home Screen.
     */
    fun ofTheDay(context: Context, mayHide: Boolean) {
        val library = context.waqar.library
        for ((kind, shown) in listOf(WidgetKind.NAME_DAY to (library.names != null), WidgetKind.HADITH_DAY to (library.hadiths != null))) {
            if (!shown && !mayHide) continue
            val part = ComponentName(context, receivers.getValue(kind).java)
            val wanted = if (shown) PackageManager.COMPONENT_ENABLED_STATE_ENABLED else PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
            runCatching {
                if (context.packageManager.getComponentEnabledSetting(part) != wanted) context.packageManager.setComponentEnabledSetting(part, wanted, PackageManager.DONT_KILL_APP)
            }
            if (shown) restyled(context, kind)
        }
    }

    /** Whether the phone's Home Screen takes a widget offered by the app. */
    fun canAdd(context: Context): Boolean = AppWidgetManager.getInstance(context)?.isRequestPinAppWidgetSupported == true

    /** Asks the phone to put [kind] on the Home Screen; the phone shows its own question. */
    fun add(context: Context, kind: WidgetKind) {
        runCatching { AppWidgetManager.getInstance(context)?.requestPinAppWidget(ComponentName(context, receivers.getValue(kind).java), null, null) }
    }

    /** D260: the kinds on the Home Screen now, for «في جوالك». */
    fun placedKinds(context: Context): Set<WidgetKind> = runCatching { placed(context).map { it.first }.toSet() }.getOrDefault(emptySet())

    /** The kind a receiver draws, by its class name (the launcher's «تعديل الويدجت», D260). */
    internal fun kindOf(receiver: String?): WidgetKind? = receivers.entries.firstOrNull { it.value.java.name == receiver }?.key

    private val adhkarKinds = setOf(WidgetKind.ADHKAR_COUNT, WidgetKind.ADHKAR_COUNT_MEDIUM)
    private val listeningKinds = setOf(WidgetKind.LISTENING, WidgetKind.LISTENING_SMALL)

    /** The recitation started, paused, stopped or changed. */
    fun listeningChanged(context: Context) {
        val app = context.applicationContext
        scope.launch { refreshKinds(app, listeningKinds) }
    }

    /**
     * What a widget's own button does (D238), in the app and without opening it: «adhkar:count», «adhkar:move:±1»,
     * «listen:toggle», «listen:reciter:<key>» and «listen:surah:<n>».
     */
    internal suspend fun act(context: Context, command: String) {
        val parts = command.split(':')
        when (parts.first()) {
            "adhkar" -> {
                val app = context.waqar
                val snapshot = snapshot(context)
                val (timed, period) = WidgetAdhkarCount.section(Instant.now(), snapshot)
                val list = snapshot?.widgetAdhkar?.get(timed) ?: return
                val count = WidgetAdhkarCount.current(app.prefs.widgetAdhkarCount.value, period, list)
                val next = when (parts.getOrNull(1)) {
                    "count" -> count.counted()
                    "move" -> count.moved(parts.getOrNull(2)?.toIntOrNull() ?: return, list.items.map { it.count })
                    else -> return
                }
                withContext(Dispatchers.Main) { app.prefs.widgetAdhkarCount.value = adhkarJson.encodeToString(WidgetAdhkarCount.serializer(), next) }
                refreshKinds(context, adhkarKinds)
            }
            "listen" -> {
                withContext(Dispatchers.Main) { listen(context, parts.drop(1)) }
                refreshKinds(context, listeningKinds)
            }
        }
    }

    private val adhkarJson = kotlinx.serialization.json.Json { encodeDefaults = true }

    private fun listen(context: Context, parts: List<String>) {
        val app = context.waqar
        val listening = app.listening
        val audio = app.library.audio
        val shown = WidgetListening.of(context)
        val reciter = Reciter.of(shown.reciter) ?: Reciter.YASSER
        when (parts.firstOrNull()) {
            "toggle" -> when {
                listening.currentTrack != null -> listening.togglePause()
                listening.resume != null -> listening.resumeLast()
                else -> audio.track(reciter, shown.surah)?.let { listening.play(it) }
            }
            "reciter" -> {
                val chosen = Reciter.of(parts.getOrNull(1).orEmpty()) ?: return
                if (chosen == reciter && listening.currentTrack != null) return
                val surah = shown.surah.takeIf { audio.track(chosen, it) != null } ?: listening.lastSurah(chosen) ?: audio.surahs(chosen).firstOrNull() ?: return
                audio.track(chosen, surah)?.let { listening.play(it) }
            }
            "surah" -> {
                val surah = parts.getOrNull(1)?.toIntOrNull() ?: return
                val track = audio.track(reciter, surah) ?: Reciter.entries.firstNotNullOfOrNull { audio.track(it, surah) } ?: return
                listening.play(track)
            }
        }
    }

    /** The alarm fired. On the last stored day the app works out the next ones, so the widgets go on without being opened. */
    internal suspend fun tick(context: Context) {
        val stored = snapshot(context)
        val zone = stored?.zone
        val last = stored?.days?.lastOrNull()
        if (zone != null && last != null && last.localDay <= dayKey(Instant.now(), zone)) context.waqar.session.refreshInBackground()
        refreshNow(context)
    }

    /**
     * One alarm for the next moment a widget changes. It never wakes the phone: if the phone sleeps then, the widgets
     * change as it wakes. On time with the exact-alarm permission; without it Android may hold it back up to [LATEST].
     */
    internal fun schedule(context: Context) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val tick = PendingIntent.getBroadcast(context, 0, Intent(context, WidgetClock::class.java), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        if (placed(context).isEmpty()) { alarms.cancel(tick); return }
        val at = (snapshot(context) ?: WidgetSnapshot(0)).nextChange(Instant.now()).toEpochMilli()
        if (Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()) alarms.setExact(AlarmManager.RTC, at, tick)
        else alarms.setWindow(AlarmManager.RTC, at, LATEST, tick)
    }

    internal fun snapshot(context: Context) = WidgetSnapshot.parse(context.waqar.prefs.widgetSnapshot.value)

    /** Ten minutes: the shortest window Android grants. */
    private const val LATEST = 10 * 60_000L
}

/** The widgets' own alarm. */
class WidgetClock : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = runInBackground { Widgets.tick(context.applicationContext) }
}

/** Android also calls these after a restart and an app update, so the alarm comes back by itself. */
abstract class WaqarWidget(kind: WidgetKind) : GlanceAppWidgetReceiver() {
    override val glanceAppWidget: GlanceAppWidget = HomeWidget(kind)

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        Widgets.now = Instant.now()
        super.onUpdate(context, appWidgetManager, appWidgetIds)
        Widgets.schedule(context)
    }

    override fun onDisabled(context: Context) {
        super.onDisabled(context)
        Widgets.schedule(context)
    }
}

// Never rename these: a new name removes the widgets people have placed.
class NextPrayerWidget : WaqarWidget(WidgetKind.NEXT_PRAYER)
class ResumeQuranWidget : WaqarWidget(WidgetKind.RESUME_QURAN)
class AdhkarWidget : WaqarWidget(WidgetKind.ADHKAR)
class QiblaWidget : WaqarWidget(WidgetKind.QIBLA)
class PrayerTimesWidget : WaqarWidget(WidgetKind.PRAYER_TIMES)
class DailyWirdWidget : WaqarWidget(WidgetKind.DAILY_WIRD)
class DailySummaryWidget : WaqarWidget(WidgetKind.DAILY_SUMMARY)
class DailyDuaWidget : WaqarWidget(WidgetKind.DAILY_DUA)
class PrayerRingWidget : WaqarWidget(WidgetKind.PRAYER_RING)
class HijriDateWidget : WaqarWidget(WidgetKind.HIJRI_DATE)
class KhatmaWidget : WaqarWidget(WidgetKind.KHATMA)
class DailyVerseWidget : WaqarWidget(WidgetKind.DAILY_VERSE)
class ApprovedPrayerWidget : WaqarWidget(WidgetKind.APPROVED_PRAYER)
class PrayerListWidget : WaqarWidget(WidgetKind.PRAYER_LIST)
class AdhkarCountWidget : WaqarWidget(WidgetKind.ADHKAR_COUNT)
class AdhkarCountMediumWidget : WaqarWidget(WidgetKind.ADHKAR_COUNT_MEDIUM)
class ListeningWidget : WaqarWidget(WidgetKind.LISTENING)
class ListeningSmallWidget : WaqarWidget(WidgetKind.LISTENING_SMALL)
/** D243: «من وقار». */
class FromWaqarWidget : WaqarWidget(WidgetKind.PANEL)
class PrayerTidyWidget : WaqarWidget(WidgetKind.PRAYER_TIDY)
class PrayerCountWidget : WaqarWidget(WidgetKind.PRAYER_COUNT)
/** D268: «اسم اليوم»; off in the manifest, see [Widgets.ofTheDay]. */
class NameOfDayWidget : WaqarWidget(WidgetKind.NAME_DAY)
/** D293: «حديث اليوم»; off in the manifest too. */
class HadithOfDayWidget : WaqarWidget(WidgetKind.HADITH_DAY)
