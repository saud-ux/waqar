package com.saudux.waqar.data

import android.content.Context
import android.location.Location
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.saudux.waqar.core.AdhkarPeriod
import com.saudux.waqar.core.AsrMethod
import com.saudux.waqar.core.Bookmark
import com.saudux.waqar.core.CalcMethod
import com.saudux.waqar.core.CalcSettings
import com.saudux.waqar.core.City
import com.saudux.waqar.core.CityCatalog
import com.saudux.waqar.core.DailyContent
import com.saudux.waqar.core.GeoPoint
import com.saudux.waqar.core.HighLatitude
import com.saudux.waqar.core.IqamaRule
import com.saudux.waqar.core.LocalState
import com.saudux.waqar.core.LocalStateStore
import com.saudux.waqar.core.MethodPolicy
import com.saudux.waqar.core.MethodResolution
import com.saudux.waqar.core.NoticeKind
import com.saudux.waqar.core.NoticePlanner
import com.saudux.waqar.core.PanelDefaults
import com.saudux.waqar.core.PlaceResolution
import com.saudux.waqar.core.PlaceSource
import com.saudux.waqar.core.NameReminder
import com.saudux.waqar.core.PanelCustomReminders
import com.saudux.waqar.core.PlannedCustomNotice
import com.saudux.waqar.core.PlannedNotice
import com.saudux.waqar.core.Prayer
import com.saudux.waqar.core.PrayerCalculator
import com.saudux.waqar.core.PrayerDay
import com.saudux.waqar.core.PrayerMoment
import com.saudux.waqar.core.PrayerTimeline
import com.saudux.waqar.core.QuranResume
import com.saudux.waqar.core.QuranStore
import com.saudux.waqar.core.ReadingPosition
import com.saudux.waqar.core.ReminderPreferences
import com.saudux.waqar.core.ResolvedPlace
import com.saudux.waqar.core.TimeZoneResolver
import com.saudux.waqar.core.VerseKey
import com.saudux.waqar.core.WidgetDay
import com.saudux.waqar.core.WidgetSnapshot
import com.saudux.waqar.core.Words
import com.saudux.waqar.core.dayKey
import com.saudux.waqar.core.tr
import com.saudux.waqar.notify.AdhanOption
import com.saudux.waqar.notify.AdhanSound
import com.saudux.waqar.notify.LockNotice
import com.saudux.waqar.notify.NoticeScheduler
import com.saudux.waqar.notify.RamadanNotice
import com.saudux.waqar.widget.Widgets
import java.time.Duration
import java.time.Instant
import java.time.LocalDate
import java.time.LocalTime
import java.time.ZoneId
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.builtins.MapSerializer
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.double
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/** Reminder timing from the notification settings. Null means the planner's own default. */
@Serializable
data class ReminderOptions(
    val minutesBeforeAdhan: Int = 10,
    /** D188: a prayer missing here follows [minutesBeforeAdhan]. */
    val minutesBeforeByPrayer: Map<Prayer, Int> = emptyMap(),
    val minutesAfterAdhan: Int = 10,
    val dailyQuranHour: Int? = null,
    val dailyQuranMinute: Int? = null,
    val fridayHour: Int? = null,
    val fridayMinute: Int? = null,
    val morningAdhkarMinutesAfterFajr: Int? = null,
    val eveningAdhkarMinutesAfterAsr: Int? = null,
    val lastThirdMinutesAfterStart: Int? = null,
) {
    /** D243: a prayer never set follows the panel's minutes, then [minutesBeforeAdhan] (never changed on screen). */
    fun minutesBefore(prayer: Prayer): Int = minutesBeforeByPrayer[prayer] ?: PanelSettings.minutes(NoticeKind.BEFORE_PRAYER) ?: minutesBeforeAdhan
    /** D191: 8:00 and 11:00 until the user changes them; D243: the panel's time before that. */
    val dailyQuran: LocalTime get() = PanelSettings.time(NoticeKind.DAILY_QURAN)?.takeIf { dailyQuranHour == null } ?: LocalTime.of(dailyQuranHour ?: 8, dailyQuranMinute ?: 0)
    val friday: LocalTime get() = PanelSettings.time(NoticeKind.FRIDAY)?.takeIf { fridayHour == null } ?: LocalTime.of(fridayHour ?: 11, fridayMinute ?: 0)
    /** D243: the person's own minutes, else the panel's, else the app's. */
    val morningMinutes: Int get() = morningAdhkarMinutesAfterFajr ?: PanelSettings.minutes(NoticeKind.MORNING_ADHKAR) ?: 15
    val eveningMinutes: Int get() = eveningAdhkarMinutesAfterAsr ?: PanelSettings.minutes(NoticeKind.EVENING_ADHKAR) ?: 15
    val lastThirdMinutes: Int get() = lastThirdMinutesAfterStart ?: PanelSettings.minutes(NoticeKind.LAST_THIRD) ?: 0
}

/** Where the prayer location stands, for honest screens. */
sealed interface PlaceStatus {
    data object NotSet : PlaceStatus
    data object Locating : PlaceStatus
    data object Resolved : PlaceStatus
    /** Restored from the last launch and not refreshed yet. */
    data object LastKnown : PlaceStatus
    data class Unavailable(/** In Arabic; the screen that shows it translates it. */ val explanation: String) : PlaceStatus
}

/**
 * D237: the first automatic place ever is found on Home while the logo draws itself (D252; before, the radar on the map of the Kingdom).
 * Times are epoch milliseconds: when the search began and when the place came.
 */
sealed interface FirstLocationMoment {
    val sinceMillis: Long
    data class Scanning(override val sinceMillis: Long) : FirstLocationMoment
    data class Found(override val sinceMillis: Long, val atMillis: Long, val latitude: Double, val longitude: Double, val name: String) : FirstLocationMoment
}

/**
 * The app's shared state: place, prayer times, reminders and the user's saved progress. Screens read
 * these properties directly and redraw when they change. Call it from the main thread only.
 */
class WaqarSession(private val context: Context, private val prefs: Prefs, private val library: Library) {
    private val scope = CoroutineScope(Dispatchers.Main.immediate + Job())
    private val driver = LocationDriver(context)
    private val scheduler = NoticeScheduler(context, prefs)
    private val loading = Mutex()
    private val replanning = Mutex()
    private var loaded = false
    private var store: LocalStateStore? = null
    private var hiddenCities: List<CityCatalog> = emptyList()
    private var moroccoHeights: Map<String, Double> = emptyMap()
    private var moroccoGps: Pair<GeoPoint, Double>? = null
    /** D243: the panel's minutes are added to every time. */
    private val calculator = PrayerCalculator(::moroccoHeight) { PanelSettings.prayerOffsets }
    private var lastFix: GeoPoint? = null
    private var lastLocationRequest: Instant? = null
    private var computedDay: String? = null
    private var boundaryJob: Job? = null
    private var replanJob: Job? = null

    var saved by mutableStateOf(LocalState()); private set
    var days by mutableStateOf(emptyList<PrayerDay>()); private set
    /** Shown once by the root screen, which then sets it back to null. */
    var errorMessage by mutableStateOf<String?>(null)
    var place by mutableStateOf<ResolvedPlace?>(null); private set
    var placeStatus by mutableStateOf<PlaceStatus>(PlaceStatus.NotSet); private set
    /** D237: set only while the very first automatic place is searched for and shown on Home. */
    var firstLocationMoment by mutableStateOf<FirstLocationMoment?>(null); private set
    /** D237: one more each time the user picks a city, for Home's «صارت المواقيت حسب …». */
    var cityChoiceCount by mutableIntStateOf(0); private set
    var method by mutableStateOf<MethodResolution>(MethodResolution.NeedsUserChoice(null)); private set
    var highLatitudeApproximation by mutableStateOf(false); private set
    var ramadanIshaRule by mutableStateOf(false); private set
    /** The sun does not rise or set here today, so there are no times. */
    var calculationUnavailable by mutableStateOf(false); private set
    var calculation by mutableStateOf(prefs.calculation.decode(CalcSettings.serializer()) ?: CalcSettings()); private set
    var enabledKinds by mutableStateOf(savedKinds().orEmpty()); private set
    /** D242: the person's choice by id ("first", "second", "system" or a sound from the panel), kept as chosen. */
    var adhanSoundId by mutableStateOf(prefs.adhanSound.value); private set
    /** What the adhan plays now: the choice, or the first adhan while the choice is hidden or not on the phone. */
    val adhanSound: AdhanOption get() = AdhanSounds.resolve(adhanSoundId)
    var iqamaRules by mutableStateOf(prefs.iqama.decode(iqamaSerializer).orEmpty()); private set
    var reminderOptions by mutableStateOf(prefs.reminderOptions.decode(ReminderOptions.serializer()) ?: ReminderOptions()); private set
    var fastingDays by mutableStateOf(prefs.fastingDays.value.split(',').filter { it.isNotEmpty() }.toSet()); private set
    var notificationsAllowed by mutableStateOf(scheduler.isAllowed); private set
    /** Android may hold reminders back a little when this is off. */
    var exactAlarmsAllowed by mutableStateOf(scheduler.canBeExact); private set
    var locationAllowed by mutableStateOf(driver.isAllowed); private set
    /** D233: «السماح طوال الوقت»; before Android 10 the location itself is enough. */
    var backgroundLocationAllowed by mutableStateOf(driver.isAllowedInBackground); private set
    /** Moves at each prayer time and at midnight, so "today" and "next" are read again. */
    var clock by mutableStateOf(Instant.now()); private set
    var cities by mutableStateOf<CityCatalog?>(null); private set
    /** D243: the bundled list alone; [cities] also has the panel's added cities. */
    private var bundledCities: CityCatalog? = null
    /** D243: the panel's reminders this person switched off, by id. */
    var customRemindersOff by mutableStateOf(prefs.customRemindersOff.value.split(',').filter { it.isNotEmpty() }.toSet()); private set

    // Launch and foreground

    /** Safe to call many times; alarms and widgets use it without any screen. */
    suspend fun load() = loading.withLock {
        if (loaded) return@withLock
        withContext(Dispatchers.IO) {
            val opened = runCatching { LocalStateStore(context.filesDir) }
            val main = runCatching { CityCatalog.parse(library.text("Cities/waqar_cities.json")) }.getOrNull()
            val moroccoText = library.text("Cities/waqar_location_only_cities.json")
            val hidden = listOf(moroccoText, library.text("Cities/waqar_location_only_uk_cities.json")).map(CityCatalog::parse)
            val heights = Json.parseToJsonElement(moroccoText).jsonObject["elevation_m"]?.jsonObject.orEmpty().mapValues { it.value.jsonPrimitive.double }
            library.quran
            withContext(Dispatchers.Main) {
                store = opened.getOrNull()
                store?.let { saved = it.state }
                if (opened.isFailure) errorMessage = tr("تعذّر فتح بياناتك المحلية. لم تُحذف البيانات.")
                else if (store?.quarantinedFile != null) errorMessage = tr("استُعيدت بيانات الحفظ الافتراضية، واحتُفظ بنسخة من الملف التالف للمراجعة.")
                bundledCities = main; cities = main?.let { it.withExtra(PanelSettings.extraCities(it)) }; hiddenCities = hidden; moroccoHeights = heights
                restorePlace()
                loaded = true
                recalculate()
            }
        }
    }

    /** The app came to the front: read the phone's permissions again, and ask for one fix at most every five minutes. */
    fun refreshWhenOpened() {
        scope.launch {
            load()
            readPermissions()
            if (computedDay != todayInPlace()) recalculate() else { clock = Instant.now(); scheduleBoundary() }
            val due = lastLocationRequest?.let { Duration.between(it, Instant.now()) > Duration.ofMinutes(5) } ?: true
            if (isAutomatic && locationAllowed && due) locate()
            replan()
        }
    }

    fun readPermissions() {
        locationAllowed = driver.isAllowed
        exactAlarmsAllowed = scheduler.canBeExact
        notificationsAllowed = scheduler.isAllowed
        // D26: the first grant turns on the adhan, the reminder before it and the iqama.
        if (notificationsAllowed && savedKinds() == null) saveKinds(PanelDefaults.firstNotices() ?: NoticeKind.afterFirstGrant)
        backgroundLocationAllowed = driver.isAllowedInBackground
        followTravel()
        // D235: a permission given or taken back shows or removes the lock screen's notice.
        LockNotice.refresh(context)
        // Design 107: and the Ramadan countdown.
        RamadanNotice.refresh(context)
    }

    /** D233: Android's own updates while travelling, only in automatic mode and with «السماح طوال الوقت». */
    private fun followTravel() = driver.followInBackground(isAutomatic && locationAllowed && backgroundLocationAllowed)

    // Location: only after the user's own tap

    val isAutomatic: Boolean get() = prefs.locationMode.value == AUTOMATIC
    val manualCity: City? get() = prefs.locationMode.value.toIntOrNull()?.let { cities?.city(it) }

    /** Call after Android's own permission question was answered. */
    fun useCurrentLocation() {
        readPermissions()
        prefs.locationMode.value = AUTOMATIC
        followTravel()
        if (place?.source == PlaceSource.MANUAL_CITY) { place = null; recalculate() }
        if (!locationAllowed) { placeStatus = if (place == null) denied else PlaceStatus.LastKnown; firstLocationMoment = null; return }
        locate()
    }

    /** Stays while travelling until the user goes back to automatic. */
    fun selectCity(city: City) {
        prefs.locationMode.value = city.id.toString()
        followTravel()
        adopt(ResolvedPlace.manual(city, Instant.now()))
        cityChoiceCount++
    }

    private fun restorePlace() {
        if (!isAutomatic) {
            val city = manualCity
            if (city == null) placeStatus = PlaceStatus.Unavailable("لم نعد نجد المدينة المختارة في القائمة. اختر مدينتك مجددًا.")
            else { place = ResolvedPlace.manual(city, Instant.now()); placeStatus = PlaceStatus.Resolved }
            return
        }
        prefs.lastPlace.decode(ResolvedPlace.serializer())?.takeIf { it.source != PlaceSource.MANUAL_CITY }?.let {
            place = it; placeStatus = PlaceStatus.LastKnown
            // Found before D237: the logo moment is not shown again.
            prefs.firstPlaceFound.value = true
        }
    }

    private fun locate() {
        lastLocationRequest = Instant.now()
        if (place == null) {
            placeStatus = PlaceStatus.Locating
            // D237: only the first automatic search ever; travelling never shows it.
            if (firstLocationMoment == null && isAutomatic && !prefs.firstPlaceFound.value) firstLocationMoment = FirstLocationMoment.Scanning(System.currentTimeMillis())
        }
        scope.launch { consider(driver.current()) }
    }

    /**
     * D233: a fix the phone sent while travelling with WAQAR closed. The same rules as one asked for on screen;
     * a new city gives new times, reminders and widgets.
     */
    suspend fun travelFix(location: Location) = withContext(Dispatchers.Main) {
        load()
        readPermissions()
        if (!isAutomatic || !locationAllowed) return@withContext
        // After a restart the last fix is the stored place's.
        if (lastFix == null) lastFix = place?.point
        consider(location)
        replanJob?.cancel()
        replanNow()
    }

    private suspend fun consider(location: Location?) {
        if (!isAutomatic) return
        val point = location?.let { GeoPoint.of(it.latitude, it.longitude) }
        val now = Instant.now()
        val usable = location != null && point != null && location.accuracy <= 5_000 &&
            Duration.between(Instant.ofEpochMilli(location.time), now).abs() <= Duration.ofMinutes(15)
        when {
            !usable -> if (place == null) {
                placeStatus = PlaceStatus.Unavailable("تعذّر تحديد موقعك الآن. حاول لاحقًا أو اختر مدينتك يدويًا.")
                firstLocationMoment = null
            }
            // Less than 10 km away: the same city, nothing to work out again.
            lastFix?.let { it.distanceMeters(point) < 10_000 } == true && place != null -> placeStatus = PlaceStatus.Resolved
            else -> { lastFix = point; resolve(location, point, now) }
        }
    }

    private suspend fun resolve(location: Location, point: GeoPoint, now: Instant) {
        val vertical = location.verticalAccuracyMeters
        if (location.hasAltitude() && location.hasVerticalAccuracy() && vertical > 0 && vertical <= 50) moroccoGps = point to location.altitude
        val described = driver.describe(point.latitude, point.longitude)
        val nearby = withContext(Dispatchers.Default) {
            (listOfNotNull(cities) + hiddenCities).flatMap { it.nearby(point, TimeZoneResolver.SEARCH_RADIUS_KM) }.sortedBy { it.distanceKm }
        }
        if (!isAutomatic) return
        when (val result = TimeZoneResolver.resolve(point.latitude, point.longitude, null, described?.countryCode, described?.name,
            nearby, ZoneId.systemDefault(), now)) {
            // Android's geocoder has no time zone: the zone is the nearest cities', the name and country are the geocoder's.
            is PlaceResolution.Resolved -> adopt(result.place.copy(
                countryCode = described?.countryCode?.uppercase() ?: result.place.countryCode,
                cityName = described?.name?.trim()?.ifEmpty { null } ?: result.place.cityName,
            ))
            is PlaceResolution.Unavailable -> {
                if (place == null) firstLocationMoment = null
                placeStatus = if (place != null) PlaceStatus.LastKnown else PlaceStatus.Unavailable(
                    if (result.reason == PlaceResolution.Reason.TIME_ZONE_AMBIGUOUS) "موقعك قريب من حدود منطقة زمنية أخرى، ولا يمكن التحقق منها الآن. اختر مدينتك يدويًا."
                    else "تعذّر التحقق من المنطقة الزمنية لموقعك. اختر مدينتك يدويًا أو حاول لاحقًا.",
                )
            }
        }
    }

    private fun adopt(new: ResolvedPlace) {
        place = new
        placeStatus = PlaceStatus.Resolved
        // One record, about 1 km precise, and no history.
        if (new.source == PlaceSource.MANUAL_CITY) prefs.lastPlace.value = "" else prefs.lastPlace.encode(ResolvedPlace.serializer(), new.roundedForStorage())
        if (new.source == PlaceSource.MANUAL_CITY) firstLocationMoment = null
        else {
            prefs.firstPlaceFound.value = true
            (firstLocationMoment as? FirstLocationMoment.Scanning)?.let {
                firstLocationMoment = FirstLocationMoment.Found(it.sinceMillis, System.currentTimeMillis(), new.latitude, new.longitude,
                    new.cityName ?: tr("موقعك الحالي"))
            }
        }
        recalculate()
    }

    /** Home calls this when the logo's sheet has faded into it (D237, D252). */
    fun finishFirstLocationMoment() { firstLocationMoment = null }

    /** D147: Morocco's Maghrib and sunrise depend on the ground's height. */
    private fun moroccoHeight(point: GeoPoint): Double {
        moroccoGps?.let { (at, metres) -> if (at.distanceMeters(point) < 2_000) return metres }
        val near = hiddenCities.firstOrNull()?.nearest(point)?.takeIf { it.distanceKm <= 25 } ?: return 0.0
        return moroccoHeights[near.city.id.toString()] ?: 0.0
    }

    // Prayer times

    val zone: ZoneId get() = place?.zone ?: ZoneId.systemDefault()
    /** «موقعك الحالي» when the name is not certain; null without a place. */
    val city: String? get() = place?.let { it.cityName ?: tr("موقعك الحالي") }
    val today: PrayerDay? get() = PrayerTimeline.today(days, maxOf(clock, Instant.now()))
    val upcoming: PrayerMoment? get() = PrayerTimeline.next(days, maxOf(clock, Instant.now()))
    val todayKey: String get() = dayKey(Instant.now(), zone)
    private fun todayInPlace() = place?.zone?.let { dayKey(Instant.now(), it) }

    /** The place's name, the waiting notices and the widgets are written again. */
    fun languageChanged() {
        val now = place
        place = when {
            now == null -> null
            now.source == PlaceSource.MANUAL_CITY -> manualCity?.let { now.copy(cityName = it.displayName) } ?: now
            else -> now.copy(cityName = now.point?.let { cities?.nearest(it) }?.takeIf { it.distanceKm <= TimeZoneResolver.NEAREST_CITY_NAME_MAX_KM }?.city?.displayName ?: now.cityName)
        }
        if (loaded) recalculate()
        // The phone names the place itself when it is asked again.
        lastFix = null
        if (isAutomatic && locationAllowed && place != null) locate()
    }

    /** Today and the next two local days, in the place's own zone. */
    private fun recalculate() {
        val now = Instant.now()
        clock = now
        val place = place
        method = MethodPolicy.resolve(place?.countryCode, calculation).takeIf { place?.zone != null } ?: MethodResolution.NeedsUserChoice(null)
        val results = if (place?.zone == null) emptyList() else
            PrayerTimeline.localDays(now, 3, zone).map { calculate(it) }
        calculationUnavailable = method is MethodResolution.Resolved && results.any { it == null }
        val good = results.filterNotNull()
        highLatitudeApproximation = good.any { it.highLatitudeApproximation }
        ramadanIshaRule = good.firstOrNull()?.ramadanIshaRule ?: false
        days = good.map { it.day }
        computedDay = todayInPlace()
        publishWidgets()
        scheduleBoundary()
        replan()
    }

    private fun calculate(date: LocalDate) = (method as? MethodResolution.Resolved)?.let { m ->
        place?.point?.let { calculator.calculate(it, date, zone, place?.cityName, m.method, calculation) }
    }

    /** Any local day, for the calendar (D25); null without a place or a method. */
    fun prayerDay(date: LocalDate): PrayerDay? = days.firstOrNull { it.date == date } ?: calculate(date)?.day

    private fun scheduleBoundary() {
        boundaryJob?.cancel()
        val now = Instant.now()
        val midnight = now.atZone(zone).toLocalDate().plusDays(1).atStartOfDay(zone).toInstant()
        val target = listOfNotNull(PrayerTimeline.next(days, now)?.time, midnight).min()
        boundaryJob = scope.launch {
            delay(Duration.between(now, target).toMillis().coerceAtLeast(0) + 1_000)
            if (computedDay != todayInPlace()) recalculate() else { clock = Instant.now(); publishWidgets(); scheduleBoundary() }
        }
    }

    fun setCalculationMethod(value: CalcMethod?) = saveCalculation(calculation.copy(method = value))
    fun setAsrMethod(value: AsrMethod) = saveCalculation(calculation.copy(asr = value))
    fun setHighLatitude(value: HighLatitude) = saveCalculation(calculation.copy(highLatitude = value))

    private fun saveCalculation(new: CalcSettings) {
        calculation = new
        prefs.calculation.encode(CalcSettings.serializer(), new)
        recalculate()
    }

    // Quran, khatma and adhkar

    val readingPosition: ReadingPosition? get() = saved.readingPosition
    val bookmarks: List<Bookmark> get() = saved.bookmarks
    val confirmedPages: Int get() = saved.confirmedPages.size

    private fun change(error: String, widgets: Boolean = false, action: (LocalStateStore) -> Unit) {
        val store = store ?: return
        runCatching { action(store) }.onFailure { errorMessage = error }
        if (saved == store.state) return
        saved = store.state
        if (widgets) publishWidgets()
    }

    /** The anchor is a verse, never a pixel offset, and it never counts toward the khatma. */
    fun saveReadingPosition(key: VerseKey, page: Int) {
        readingPosition?.let { if (it.surah == key.surah && it.ayah == key.ayah && it.page == page) return }
        change(tr("تعذّر حفظ موضع القراءة."), widgets = true) { it.saveReadingPosition(ReadingPosition(key.surah, key.ayah, page, System.currentTimeMillis())) }
        replan()
    }

    fun addBookmark(label: String, key: VerseKey, page: Int) = change(tr("تعذّر حفظ العلامة المرجعية.")) {
        val now = System.currentTimeMillis()
        it.addBookmark(label, ReadingPosition(key.surah, key.ayah, page, now), now)
    }
    /** Saved in Arabic, so in another language it is written again from its place. */
    fun label(bookmark: Bookmark): String =
        if (Words.isArabic) bookmark.label
        else library.quran?.surah(bookmark.position.surah)?.let { tr("{} — الآية {}", it.title, bookmark.position.ayah) } ?: bookmark.label
    fun removeBookmark(id: String) = change(tr("تعذّر حذف العلامة المرجعية.")) { it.removeBookmark(id) }
    /** Takes back a removal: the same bookmark in its old place. */
    fun restoreBookmark(bookmark: Bookmark, index: Int) = change(tr("تعذّر حفظ العلامة المرجعية.")) { it.restoreBookmark(bookmark, index) }
    /** The bookmark button: adds one, or takes away the one that is there. */
    fun toggleBookmark(label: String, key: VerseKey, page: Int) {
        val saved = bookmarks.firstOrNull { it.position.surah == key.surah && it.position.ayah == key.ayah }
        if (saved != null) removeBookmark(saved.id) else addBookmark(label, key, page)
    }
    fun isBookmarked(key: VerseKey) = bookmarks.any { it.position.surah == key.surah && it.position.ayah == key.ayah }
    /** Only after the user confirms; turning pages never counts one. */
    fun confirmKhatma(page: Int) = change(tr("تعذّر حفظ تقدم الختمة."), widgets = true) { it.confirmKhatmaPage(page) }
    fun undoKhatma(page: Int) = change(tr("تعذّر حفظ تقدم الختمة."), widgets = true) { it.undoKhatmaPage(page) }
    fun isKhatmaConfirmed(page: Int) = page in saved.confirmedPages
    fun adhkarCount(id: String, period: AdhkarPeriod) = saved.adhkarCount(id, period, todayKey)
    /** One tap, one count, never past the approved number. */
    fun incrementAdhkar(id: String, period: AdhkarPeriod, target: Int) = change(tr("تعذّر حفظ عدّاد الذكر.")) { it.incrementAdhkar(id, period, target, todayKey) }

    // Reminders

    fun toggleNotice(kind: NoticeKind) { saveKinds(if (kind in enabledKinds) enabledKinds - kind else enabledKinds + kind); replan() }

    fun setIqamaRule(prayer: Prayer, rule: IqamaRule?) {
        iqamaRules = if (rule?.isValid == true) iqamaRules + (prayer to rule) else iqamaRules - prayer
        prefs.iqama.encode(iqamaSerializer, iqamaRules)
        replan()
    }

    fun saveReminderOptions(new: ReminderOptions) {
        reminderOptions = new
        prefs.reminderOptions.encode(ReminderOptions.serializer(), new)
        replan()
    }

    fun chooseAdhanSound(id: String) {
        adhanSoundId = id
        prefs.adhanSound.value = id
        replan()
    }
    fun chooseAdhanSound(sound: AdhanSound) { chooseAdhanSound(sound.id) }
    fun chooseAdhanSound(sound: AdhanOption) { chooseAdhanSound(sound.id) }

    /** D243: the panel changed its reminders, words, colours or widget ([times]: its prayer offsets). */
    fun panelChanged(times: Boolean) {
        if (!loaded) return
        if (times) recalculate() else { publishWidgets(); replan() }
    }

    /** D243: the panel added or removed cities; a chosen one that is gone stays until another is chosen. */
    fun panelCitiesChanged() {
        cities = bundledCities?.let { it.withExtra(PanelSettings.extraCities(it)) } ?: return
    }

    /** D243: one of the panel's reminders on this phone. */
    fun toggleCustomReminder(id: String) {
        customRemindersOff = if (id in customRemindersOff) customRemindersOff - id else customRemindersOff + id
        prefs.customRemindersOff.value = customRemindersOff.sorted().joinToString(",")
        replan()
    }

    /** D266: «ذكّرني باسم اليوم». */
    fun setNameReminder(on: Boolean) {
        prefs.nameReminder.value = on
        replan()
    }

    /** D276: its time, the person's own. */
    fun setNameReminderTime(time: LocalTime) {
        prefs.nameReminderAt.value = (time.hour * 60 + time.minute).toString()
        replan()
    }

    /** D242: the panel changed the sounds: the waiting adhan notices take the right sound and channel. */
    fun adhanSoundsChanged() {
        // Before the first load the days are not known yet; opening the app or the next alarm plans with the new list.
        if (loaded) replan()
    }

    /** Iftar reminders come only on days the user marks; past days are dropped. */
    fun setFasting(fasting: Boolean, localDay: String) {
        fastingDays = (if (fasting) fastingDays + localDay else fastingDays - localDay).filter { it >= todayKey }.toSet()
        prefs.fastingDays.value = fastingDays.sorted().joinToString(",")
        replan()
    }

    val fastingCandidateDays: List<String> get() = PrayerTimeline.localDays(Instant.now(), 2, zone).map { it.toString() }

    private fun savedKinds(): Set<NoticeKind>? =
        prefs.enabledKinds.value.ifEmpty { null }?.split(',')?.mapNotNull(NoticeKind::fromId)?.toSet()

    private fun saveKinds(kinds: Set<NoticeKind>) {
        enabledKinds = kinds
        // "none" keeps "everything off" apart from "never chosen".
        prefs.enabledKinds.value = kinds.map { it.id }.sorted().joinToString(",").ifEmpty { "none" }
    }

    /** The scheduled plan and the one the settings page shows come from these same values. */
    private fun reminderPreferences() = ReminderPreferences(
        // D32: the after-prayer notice is no longer offered or sent, and no text names the city.
        enabledKinds = enabledKinds - NoticeKind.AFTER_PRAYER,
        includeCityName = false,
        preAdhanMinutes = PanelSettings.minutes(NoticeKind.BEFORE_PRAYER) ?: reminderOptions.minutesBeforeAdhan,
        preAdhanMinutesByPrayer = reminderOptions.minutesBeforeByPrayer,
        afterAdhanMinutes = PanelSettings.minutes(NoticeKind.AFTER_PRAYER) ?: reminderOptions.minutesAfterAdhan,
        iqamaRules = iqamaRules,
        morningAdhkarMinutesAfterFajr = reminderOptions.morningMinutes,
        eveningAdhkarMinutesAfterAsr = reminderOptions.eveningMinutes,
        lastThirdMinutesAfterStart = reminderOptions.lastThirdMinutes,
        dailyQuran = reminderOptions.dailyQuran,
        friday = reminderOptions.friday,
        iftarEligibleLocalDays = fastingDays,
        quranResume = readingPosition?.let { p -> library.quran?.surah(p.surah)?.let { QuranResume(it.shownName, p.page) } },
        panel = PanelSettings.reminders,
    )

    /** D243: the panel's own reminders that are on, in the place's zone. */
    fun plannedCustomNotices(): List<PlannedCustomNotice> =
        if (place?.zone == null) emptyList() else {
            // D266: the name's own daily reminder goes with them.
            val name = NameReminder.of(NamesStore.panel, prefs.nameReminderAt.value).takeIf { prefs.nameReminder.value && library.names != null }
            PanelCustomReminders.plan(PanelSettings.customReminders + listOfNotNull(name), customRemindersOff, zone, Instant.now())
        }

    /** D128: what the settings will send, soonest first, whether or not Android allows it yet. */
    fun plannedNotices(): List<PlannedNotice> = NoticePlanner.plan(days, reminderPreferences(), notificationsAuthorized = true, now = Instant.now())

    private fun replan() {
        replanJob?.cancel()
        replanJob = scope.launch { delay(300); replanNow() }
    }

    /** Used directly by alarms and after a restart, when there is no screen. */
    suspend fun replanNow() = replanning.withLock {
        val plan = if (notificationsAllowed) plannedNotices() else emptyList()
        val sound = adhanSound
        val custom = if (notificationsAllowed) plannedCustomNotices() else emptyList()
        withContext(Dispatchers.Default) { scheduler.replace(plan, sound, custom) }
    }

    /** An alarm, a restart or a clock change woke the app: times, reminders and widgets are worked out again. */
    suspend fun refreshInBackground() {
        withContext(Dispatchers.Main) {
            load()
            readPermissions()
            recalculate()
            replanJob?.cancel()
            replanNow()
        }
    }

    // Widgets

    private fun publishWidgets() {
        if (!loaded) return
        val now = Instant.now()
        val quran = library.quran
        val position = readingPosition
        val snapshot = WidgetSnapshot(
            savedAt = now.toEpochMilli(),
            city = city,
            zoneId = place?.zoneId,
            days = days.map { d -> WidgetDay(d.localDay, d.times.mapValues { it.value.toEpochMilli() }, d.sunrise?.toEpochMilli()) },
            quranPage = position?.page,
            quranSurah = position?.let { quran?.surah(it.surah)?.shownName },
            quranAyah = position?.ayah,
            quranAyahText = position?.let { quran?.verse(VerseKey(it.surah, it.ayah)) }?.let { QuranStore.displayText(it.uthmani) },
            khatmaPages = confirmedPages,
            adhkarReleased = library.adhkar.entries.any { it.mayPublish(verifiedQuran = false) },
            dailyTexts = quran?.let { DailyContent.widgetTexts(now, zone, it) }.orEmpty(),
            adhkarOpeners = DailyContent.adhkarOpeners(library.adhkar, verifiedQuran = quran != null),
            widgetAdhkar = DailyContent.widgetAdhkar(library.adhkar, verifiedQuran = quran != null),
            panelWidget = PanelSettings.widget,
        )
        val old = WidgetSnapshot.parse(prefs.widgetSnapshot.value)
        if (old?.copy(savedAt = 0) != snapshot.copy(savedAt = 0)) prefs.widgetSnapshot.value = snapshot.toJson()
        Widgets.refresh(context)
        LockNotice.refresh(context)
        RamadanNotice.refresh(context)
    }

    private companion object {
        const val AUTOMATIC = "automatic"
        val iqamaSerializer = MapSerializer(Prayer.serializer(), IqamaRule.serializer())
        val denied = PlaceStatus.Unavailable("صلاحية الموقع غير مفعّلة. فعّلها من إعدادات الجهاز أو اختر مدينتك يدويًا.")
    }
}
