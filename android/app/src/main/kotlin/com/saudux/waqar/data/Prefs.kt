package com.saudux.waqar.data

import android.content.Context
import android.content.SharedPreferences
import androidx.compose.runtime.mutableStateOf
import androidx.core.content.edit
import com.saudux.waqar.core.PanelDefaults
import com.saudux.waqar.core.ReaderMushaf
import kotlin.properties.ReadWriteProperty
import kotlin.reflect.KProperty
import kotlinx.serialization.KSerializer
import kotlinx.serialization.json.Json

/**
 * Settings kept on the phone, under the iPhone's own key names. Each one is Compose state too, so a
 * screen that reads it redraws when it changes. One value per key: declare it here, once.
 */
class Prefs(context: Context) {
    private val store: SharedPreferences = context.getSharedPreferences("waqar", Context.MODE_PRIVATE)

    val appearance = string("waqar.appearance", "light", PanelDefaults.Choice.APPEARANCE)
    /** A language code; empty until one is chosen. */
    val language = string("waqar.language", "")
    val otherLanguage = string("waqar.language.other", "")
    /** D281: the languages whose meanings were offered once, with a comma between. */
    val meaningsAsked = string("waqar.enc.asked", "")
    val didShowLocationChoice = flag("waqar.didShowLocationChoice", false)

    // Session
    val enabledKinds = string("waqar.reminders.enabled", "")
    val locationMode = string("waqar.location.mode", "automatic")
    val lastPlace = string("waqar.location.lastPlace", "")
    val calculation = string("waqar.calculation.settings", "")
    val iqama = string("waqar.iqama.rules", "")
    val reminderOptions = string("waqar.reminders.options", "")
    val fastingDays = string("waqar.fasting.days", "")
    val adhanSound = string("waqar.adhan.sound", "first", PanelDefaults.Choice.ADHAN_SOUND)
    /** D243: the panel's reminders switched off on this phone, their ids with a comma between. */
    val customRemindersOff = string("waqar.reminders.customOff", "")
    /** D266: «ذكّرني باسم اليوم», off until the user turns it on. */
    val nameReminder = flag("waqar.names.reminder", false)
    /** D276: when it comes, as minutes of the day; empty is the panel's time, or 8:00. */
    val nameReminderAt = string("waqar.names.reminderMinutes", "")
    /** The alarms set now, so they can all be cancelled. */
    val scheduledIds = string("waqar.notices.scheduled", "")
    val askedForNotifications = flag("waqar.notifications.asked", false)
    val widgetSnapshot = string("waqar.widget.snapshot", "")
    /** The counting adhkar widget's own count (D238): `WidgetAdhkarCount` as JSON. */
    val widgetAdhkarCount = string("waqar.widget.adhkarCount.v1", "")
    /** D260: each widget kind's look from «الويدجت», `WidgetStyles` as JSON; a kind not in it is drawn as before. */
    val widgetStyles = string("waqar.widget.styles.v1", "")
    /** D269: the last look the person made of each widget, kept while another is shown («تصميمي»). */
    val widgetMine = string("waqar.widget.styles.mine.v1", "")
    /** The next prayer on the lock screen (D235); on until the user turns it off. */
    val lockNotice = flag("waqar.lockNotice.enabled", true, PanelDefaults.Choice.LOCK_NOTICE)
    /** Swiped away: it comes back at this moment, the next adhan (epoch milliseconds, or empty). */
    val lockNoticeHiddenUntil = string("waqar.lockNotice.hiddenUntil", "")
    /** Design 107: «عدّاد الإفطار على شاشة القفل» in Ramadan; on until the user turns it off. */
    val ramadanNotice = flag("waqar.ramadanNotice.enabled", true, PanelDefaults.Choice.RAMADAN_NOTICE)
    /** Swiped away: it comes back at this moment, the end of the stretch it was counting (epoch milliseconds, or empty). */
    val ramadanNoticeHiddenUntil = string("waqar.ramadanNotice.hiddenUntil", "")
    /** «ليس الآن» under the travel card (D233); a tap on the card asks again. */
    val backgroundLocationDeclined = flag("waqar.location.background.declined", false)
    /** D237: an automatic place was found once, so the logo moment is not shown again (D252). */
    val firstPlaceFound = flag("waqar.location.firstPlaceFound", false)

    // Quran and recitations
    val quranMode = string("waqar.quran.mode", "reading")
    val readerFontScale = string("waqar.reader.fontScale", "1.0", PanelDefaults.Choice.READER_TEXT)
    /**
     * D253: «مصحف المدينة» or «مصحف بخط متغيّر», a [ReaderMushaf]'s key. Nothing stored means none was chosen yet: the
     * first one is decided here, once, and kept, so a later change of the text size cannot move anyone to the other.
     */
    val readerMushaf = string("waqar.reader.mushaf", "").also { if (it.value.isEmpty()) it.value = ReaderMushaf.first(readerFontScale.value).key }
    /** File 104 ٣: the tajweed colours, on or off (shown only while the panel's `tajweed_button` is true). */
    val readerTajweed = flag("waqar.reader.tajweed", false)
    /** D281: a translation's id (`english_rwwad`), "none", or empty for the app's own language. */
    val quranMeaning = string("waqar.quran.meaning", "")
    /** D281: the last choice in the tafsir card: a `Tafsir` key or "meaning"; empty until one is chosen. */
    val tafsir = string("waqar.quran.tafsir", "")
    val reciter = string("waqar.recitations.reciter", "yasser_aldossary", PanelDefaults.Choice.RECITER)
    val lastPlayed = string("waqar.recitations.last", "")
    val favoriteRecitations = string("waqar.recitations.favorites", "")
    val recitationPosition = string("waqar.recitations.resume", "")

    // Adhkar
    /** D281: «إظهار المعنى», for a language other than Arabic. */
    val adhkarMeaning = flag("waqar.adhkar.showMeaning", true)
    val oneWhenTired = string("waqar.adhkar.h92.oneWhenTired.v1", "")
    val adhkarTextSize = string("waqar.adhkar.textSize.v1", "", PanelDefaults.Choice.ADHKAR_TEXT)

    // Settings pages
    /** The night sky of the prayer settings pages (D126). */
    val settingsNight = flag("waqar.settingsPages.night", true, PanelDefaults.Choice.SETTINGS_NIGHT)
    val lockWidgetTextSize = string("waqar.lockWidget.textSize.v1", "")

    // More
    val umrah = string("waqar.umrah.progress.v1", "")
    val ramadanLog = string("waqar.ramadan.log", "")
    val ramadanPlan = string("waqar.ramadan.plan", "")
    val shareFont = string("waqar.share.font", "", PanelDefaults.Choice.SHARE_FONT)
    val shareTemplate = string("waqar.share.template", "")
    val recentShares = string("waqar.share.recent", "[]")
    /** What a name's share card says under the name (D266): a `NameCardText` id. */
    val nameCardText = string("waqar.names.cardText", "")
    /** D271: the face of the name on its share card ("" is the names' own), and the sizes of the name and of the words under it. */
    val nameCardFont = string("waqar.names.cardFont", "")
    val nameCardNameSize = string("waqar.names.cardNameSize", "1")
    val nameCardWordsSize = string("waqar.names.cardWordsSize", "1")
    val shareLogo = flag("waqar.share.brandLogo", false, PanelDefaults.Choice.SHARE_LOGO)
    val shareName = flag("waqar.share.brandName", false, PanelDefaults.Choice.SHARE_NAME)
    /** The text's size on the card, 0.8 to 1.5 (D224). */
    val shareTextSize = string("waqar.share.textSize", "1.15", PanelDefaults.Choice.SHARE_TEXT)
    /** The line about al-Kahf and salawat under a Friday text (D224). */
    val shareFridayNote = flag("waqar.share.fridayNote", true, PanelDefaults.Choice.SHARE_FRIDAY_NOTE)
    /** The Friday line's colour on «سماء المدينة» (2026-12-26): "black", as before, or "white"; see `NoteInk`. */
    val shareFridayNoteInk = string("waqar.share.fridayNoteInk", "black")
    /** What goes in a shared dhikr's message (D230), as JSON: see `MessageChoices`. */
    val dhikrMessage = string("waqar.dhikr.message.v1", "")
    val feedbackNotes = string("waqar.feedback.sent.v1", "")
    /** The control panel's announcements closed on this phone (D240): their ids, newest last, comma between. */
    val dismissedAnnouncements = string("waqar.panel.dismissedAnnouncements", "")

    private fun string(key: String, default: String, choice: PanelDefaults.Choice? = null) =
        Stored(store.getString(key, null), { choice?.let { ownersFirst(it) } ?: default }) { v -> store.edit { putString(key, v) } }
    private fun flag(key: String, default: Boolean, choice: PanelDefaults.Choice? = null) =
        Stored(if (store.contains(key)) store.getBoolean(key, default) else null, { choice?.let { ownersFirst(it) }?.toBoolean() ?: default }) { v -> store.edit { putBoolean(key, v) } }

    private fun ownersFirst(choice: PanelDefaults.Choice) = PanelDefaults.of(choice)

    /** What the person chose, or, until they choose, the panel's default (D267) or the app's own. */
    class Stored<T : Any>(initial: T?, private val default: () -> T, private val save: (T) -> Unit) : ReadWriteProperty<Any?, T> {
        private val state = mutableStateOf(initial)
        var value: T
            get() = state.value ?: default()
            set(new) { if (new != state.value) { state.value = new; save(new) } }

        /** `var mode by prefs.quranMode` */
        override fun getValue(thisRef: Any?, property: KProperty<*>): T = value
        override fun setValue(thisRef: Any?, property: KProperty<*>, value: T) { this.value = value }
    }
}

private val json = Json { ignoreUnknownKeys = true; encodeDefaults = true }

/** The stored value, or null when there is none or it is damaged. */
fun <T> Prefs.Stored<String>.decode(type: KSerializer<T>): T? =
    value.ifEmpty { null }?.let { runCatching { json.decodeFromString(type, it) }.getOrNull() }

fun <T> Prefs.Stored<String>.encode(type: KSerializer<T>, new: T) { value = json.encodeToString(type, new) }
