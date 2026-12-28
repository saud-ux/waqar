package com.saudux.waqar.data

import android.content.Context
import com.saudux.waqar.core.City
import com.saudux.waqar.core.CityCatalog
import com.saudux.waqar.core.Haram
import com.saudux.waqar.core.NoticeKind
import com.saudux.waqar.core.PanelCities
import com.saudux.waqar.core.PanelColors
import com.saudux.waqar.core.PanelCustomReminder
import com.saudux.waqar.core.PanelCustomReminders
import com.saudux.waqar.core.PanelLook
import com.saudux.waqar.core.PanelNames
import com.saudux.waqar.core.PanelPrayerOffsets
import com.saudux.waqar.core.PanelReminder
import com.saudux.waqar.core.PanelReminderTexts
import com.saudux.waqar.core.PanelUmrahPoints
import com.saudux.waqar.core.PanelWidget
import com.saudux.waqar.core.PanelWidgets
import com.saudux.waqar.waqar
import java.time.LocalTime
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.JsonElement

/**
 * D243, part C of docs/backend/app-config/D243-apps.md: reminders, the panel's own reminders, prayer offsets, the
 * Umrah points, the cities, the colours and the widget «من وقار». Each value is read from [RemoteConfig.config],
 * which is Compose state, so a screen that reads one draws again when the panel changes it. [applied] does the
 * rest (alarms, times, widgets) after every new answer.
 */
object PanelSettings {
    /** One parse per answer of the panel: again only when the key's value is another object. */
    private class Memo<T>(private val key: String, private val parse: (JsonElement?) -> T) {
        private var element: JsonElement? = null
        private var value: T? = null
        private var has = false

        @Synchronized
        @Suppress("UNCHECKED_CAST")
        fun now(): T {
            val element = RemoteConfig.config.raw[key]
            if (has && element === this.element) return value as T
            return runCatching { parse(element) }.getOrElse { parse(null) }.also { this.element = element; value = it; has = true }
        }
    }

    private val reminderTexts = Memo(PanelReminderTexts.KEY, PanelReminderTexts::parse)
    private val custom = Memo(PanelCustomReminders.KEY, PanelCustomReminders::parse)
    private val offsets = Memo(PanelPrayerOffsets.KEY, PanelPrayerOffsets::parse)
    private val umrah = Memo(PanelUmrahPoints.KEY, PanelUmrahPoints::parse)
    private val palette = Memo(PanelColors.KEY, PanelColors::parse)
    private val wholeLook = Memo(PanelLook.KEY, PanelLook::parse)
    private val panelWidget = Memo(PanelWidgets.KEY, PanelWidgets::parse)

    val reminders: Map<NoticeKind, PanelReminder> get() = reminderTexts.now()
    val customReminders: List<PanelCustomReminder> get() = custom.now()
    val prayerOffsets: PanelPrayerOffsets get() = offsets.now()
    val colors: PanelColors get() = palette.now()
    /** D267: colours, corners, sizes and the small parts taken away. */
    val look: PanelLook get() = wholeLook.now()
    fun shows(part: PanelLook.Part): Boolean = look.shows(part)
    val widget: PanelWidget? get() = panelWidget.now()

    /** The panel's default minutes for [kind], for people who never changed them. */
    fun minutes(kind: NoticeKind): Int? = reminders[kind]?.minutes
    fun time(kind: NoticeKind): LocalTime? = reminders[kind]?.time

    /** The quick cities in order, or null for the app's own. */
    fun quickCities(catalog: CityCatalog?): List<Int>? =
        catalog?.let { c -> PanelCities.quick(RemoteConfig.config.raw[PanelCities.QUICK_KEY]) { c.city(it) != null } }

    /** The cities the owner added, for [bundled] (the app's own list). */
    fun extraCities(bundled: CityCatalog): List<City> = PanelCities.extra(RemoteConfig.config.raw[PanelCities.EXTRA_KEY], bundled::countryNames)

    private val keys = listOf(
        PanelReminderTexts.KEY, PanelCustomReminders.KEY, PanelPrayerOffsets.KEY, PanelUmrahPoints.KEY,
        PanelCities.QUICK_KEY, PanelCities.EXTRA_KEY, PanelColors.KEY, PanelWidgets.KEY, PanelNames.KEY,
    )
    private var last: Map<String, JsonElement?>? = null
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    /**
     * After the panel's settings were read (at start from the phone, then from the server). [atStart] only takes
     * the values: nothing is planned yet then. Afterwards each changed key does what it needs, from the main thread.
     */
    fun applied(context: Context, atStart: Boolean = false) {
        val now = keys.associateWith { RemoteConfig.config.raw[it] }
        val before = last
        last = now
        Haram.use(umrah.now())
        if (atStart) return
        fun changed(vararg names: String) = before != null && names.any { before[it] != now[it] }
        val app = context.applicationContext
        scope.launch {
            val session = app.waqar.session
            if (changed(PanelCities.EXTRA_KEY)) session.panelCitiesChanged()
            when {
                changed(PanelPrayerOffsets.KEY) -> session.panelChanged(times = true)
                changed(PanelReminderTexts.KEY, PanelCustomReminders.KEY, PanelColors.KEY, PanelWidgets.KEY, PanelNames.KEY) -> session.panelChanged(times = false)
            }
            // The widget's picture is downloaded first (again when the phone cleared it), then the widgets are drawn with it.
            val image = widget?.image
            if (image != null && widgetImage(app, image) == null) {
                withContext(Dispatchers.IO) { PanelFiles.get(app, image) }
                session.panelChanged(times = false)
            }
        }
    }

    /** The widget's picture on the phone, or null until it is there. */
    fun widgetImage(context: Context, path: String?): java.io.File? =
        path?.let { PanelFiles.file(context, it) }?.takeIf { it.exists() }
}
