import Foundation
import CoreLocation
import Combine
import UIKit
import WidgetKit
import WaqarLocalStateCore
import WaqarPrayerCore
import WaqarPresentationCore
import WaqarQuranCore
import WaqarWords

/// Reminder timing the user can change in the notification settings. Daily Quran and Friday
/// reminders have no default hour: they stay unscheduled until the user picks one.
struct WaqarReminderOptions: Codable, Equatable {
    var minutesBeforeAdhan = 10
    /// D188: each prayer's own time before its adhan, by `WaqarPrayer.rawValue`; a prayer that is
    /// not in it follows `minutesBeforeAdhan`. Optional, so options saved before it existed decode.
    var minutesBeforeByPrayer: [String: Int]?

    func minutesBefore(_ prayer: WaqarPrayer) -> Int {
        minutesBeforeByPrayer?[prayer.rawValue] ?? minutesBeforeAdhan
    }
    var minutesAfterAdhan = 10
    var dailyQuranHour: Int?
    var dailyQuranMinute: Int?
    var fridayHour: Int?
    var fridayMinute: Int?
    /// D191: when the adhkar and last-third reminders come, chosen on their settings sheets.
    /// Optional, so options saved before they existed decode; nil keeps the planner's default.
    var morningAdhkarMinutesAfterFajr: Int?
    var eveningAdhkarMinutesAfterAsr: Int?
    var lastThirdMinutesAfterStart: Int?
}

/// Where the prayer location stands, for honest UI states.
enum WaqarPlaceStatus: Equatable {
    case notSet                 // nothing chosen yet
    case locating               // waiting for a fix or the geocoder
    case resolved
    case lastKnown              // restored from the previous launch, not yet refreshed
    case unavailable(String)    // Arabic explanation
}

/// D237, D252: the first automatic place ever is found on Home while the logo draws itself.
/// `since` is when the search began; `found` is when the place came, at its coordinates and name.
enum WaqarFirstLocationMoment: Equatable {
    case scanning(since: Date)
    case found(since: Date, at: Date, latitude: Double, longitude: Double, name: String)
}

@MainActor
final class WaqarSession: ObservableObject {
    @Published private(set) var savedState = WaqarLocalState()
    @Published private(set) var days: [WaqarPrayerDay] = []
    @Published private(set) var errorMessage: String?

    // Phase 06: location, calculation, notifications.
    @Published private(set) var place: WaqarResolvedPlace?
    @Published private(set) var placeStatus: WaqarPlaceStatus = .notSet
    @Published private(set) var locationMode: WaqarLocationMode = .automatic
    @Published private(set) var locationAuthorization: WaqarLocationAuthorization = .notDetermined
    /// The «حدّث موقعي وأنا مسافر» choice (D222). True until the user chooses otherwise, so a phone that
    /// already allowed «Always» keeps its updates.
    @Published private(set) var travelUpdatesWanted = true
    @Published private(set) var calculationSettings = WaqarCalculationSettings()
    @Published private(set) var methodResolution: WaqarMethodResolution = .needsUserChoice(suggested: nil)
    @Published private(set) var highLatitudeApproximation = false
    @Published private(set) var ramadanIshaRule = false
    /// The sun does not rise or set at this place today: no times can be computed.
    @Published private(set) var calculationUnavailable = false
    @Published private(set) var enabledNoticeKinds: Set<WaqarNoticeKind> = []
    /// The sound of the adhan notice, chosen in «صوت الأذان» (D60), kept by its id (D242: "first", "second",
    /// "system" or a recording from the control panel).
    @Published private(set) var adhanSoundID = WaqarAdhanChoice.fallback.id
    @Published private(set) var notificationAuthorization: WaqarNotificationAuthorization = .notDetermined
    @Published private(set) var iqamaRules: [WaqarPrayer: WaqarIqamaRule] = [:]
    @Published private(set) var reminderOptions = WaqarReminderOptions()
    @Published private(set) var fastingDays: Set<String> = []
    @Published private(set) var scheduledNoticeCount = 0
    /// Bumped at each prayer time and local midnight so views re-read "today" and "next".
    @Published private(set) var clock = Date()
    /// D237: set only while the very first automatic place is searched for and shown on Home.
    @Published private(set) var firstLocationMoment: WaqarFirstLocationMoment?
    /// D237: bumped each time the user picks a city, for Home's «صارت المواقيت حسب …».
    @Published private(set) var cityChoiceCount = 0
    /// D243: bumped when the control panel's colours change, so the open pages draw them (WaqarPanelLookTrait).
    @Published var panelLook = 0

    private(set) var cityCatalog: WaqarCityCatalog?
    /// D243: the bundled list alone; `cityCatalog` is it with the control panel's extra places.
    private var bundledCityCatalog: WaqarCityCatalog?
    /// D243: the panel's values last applied, by key, to know which changed.
    private var appliedPanel: [String: Data?] = [:]
    /// D243: false until launch has read the bundled cities (a change heard before waits for it).
    private var panelReady = false
    /// D147: places used ONLY to find the time zone offline from the device's own location (Morocco).
    /// Never searched or listed in the city picker.
    private var locationOnlyCatalog: WaqarCityCatalog?
    /// D179: the same for the United Kingdom (with Irish places so Ireland is never taken for the UK).
    private var ukLocationOnlyCatalog: WaqarCityCatalog?
    /// Supplies the official surah name for the daily-Quran reminder (set by the app root).
    var surahName: @MainActor (Int) -> String? = { _ in nil }
    var verseText: @MainActor (WaqarVerseKey) -> WaqarVerse? = { _ in nil }

    private var store: WaqarLocalStateStore?
    private let driver = WaqarLocationDriver()
    private let calculator = WaqarAdhanSwiftAdapter()
    private let notifications = WaqarLocalNotificationAdapter()
    private let policy = WaqarLocationPolicy()
    private let defaults = UserDefaults.standard
    private var lastFix: WaqarLocationFix?
    private var lastWidgetSnapshot: WaqarWidgetSnapshot?
    private var lastLocationRequest: Date?
    private var computedDayKey: String?
    private var boundaryTask: Task<Void, Never>?
    private var rescheduleTask: Task<Void, Never>?
    /// D242: the sound the waiting adhan notices carry, to know when a new sound list changes it.
    private var scheduledAdhanSound: WaqarAdhanChoice?

    private enum Key {
        static let enabledKinds = "waqar.reminders.enabled"      // unchanged since Phase 04
        static let locationMode = "waqar.location.mode"
        static let travelUpdates = "waqar.location.travelUpdates"
        static let lastPlace = "waqar.location.lastPlace"
        static let calculation = "waqar.calculation.settings"
        static let iqama = "waqar.iqama.rules"
        static let options = "waqar.reminders.options"
        static let fasting = "waqar.fasting.days"
        static let adhanSound = "waqar.adhan.sound"
        /// D237: true once an automatic place was ever found, so the first-location moment shows only the first time.
        static let firstPlaceFound = "waqar.location.firstPlaceFound"
        /// UI tests pass `-waqar.uitest.resetPrayerSettings YES` to start from a clean state.
        static let uiTestReset = "waqar.uitest.resetPrayerSettings"
    }

    init() {
        if defaults.bool(forKey: Key.uiTestReset) {
            for key in [Key.enabledKinds, Key.locationMode, Key.travelUpdates, Key.lastPlace, Key.calculation, Key.iqama, Key.options, Key.fasting, Key.adhanSound,
                        Key.firstPlaceFound] {
                defaults.removeObject(forKey: key)
            }
        }
        enabledNoticeKinds = Set((savedKinds() ?? []))
        adhanSoundID = defaults.string(forKey: Key.adhanSound) ?? WaqarAdhanChoice.fallback.id
        locationMode = decode(WaqarLocationMode.self, Key.locationMode) ?? .automatic
        calculationSettings = decode(WaqarCalculationSettings.self, Key.calculation) ?? WaqarCalculationSettings()
        reminderOptions = decode(WaqarReminderOptions.self, Key.options) ?? WaqarReminderOptions()
        fastingDays = Set(defaults.stringArray(forKey: Key.fasting) ?? [])
        let rules = decode([String: WaqarIqamaRule].self, Key.iqama) ?? [:]
        iqamaRules = Dictionary(uniqueKeysWithValues: rules.compactMap { key, rule in
            WaqarPrayer(rawValue: key).map { ($0, rule) }
        })
        locationAuthorization = driver.authorization
        travelUpdatesWanted = defaults.object(forKey: Key.travelUpdates) as? Bool ?? true
        driver.travelUpdatesWanted = travelUpdatesWanted
        driver.automaticMode = locationMode == .automatic
        driver.onAuthorization = { [weak self] status in self?.locationAuthorizationChanged(status) }
        driver.onLocation = { [weak self] location, event in self?.handleLocation(location, event: event) }
        driver.onError = { [weak self] in self?.locationFailed() }
    }

    // MARK: - Launch and foreground

    func loadPersistedData() async {
        guard store == nil else { return }
        do {
            let directory = try WaqarLocalStateStore.defaultStorageDirectory()
            let newStore = try WaqarLocalStateStore(directory: directory)
            store = newStore
            savedState = await newStore.snapshot()
            // Apply queued AppIntent confirmations before publishing a fresh widget snapshot.
            // The widget cannot access this private Application Support store directly.
            await reconcileWidgetPrayerConfirmations()
            if await newStore.recoveryNotice != nil {
                errorMessage = tr("استُعيدت بيانات الحفظ الافتراضية، واحتُفظ بنسخة من الملف التالف للمراجعة.")
            }
        } catch {
            errorMessage = tr("تعذّر فتح بياناتك المحلية. لم تُحذف البيانات.")
        }
        if let url = Bundle.main.url(forResource: "waqar_cities", withExtension: "json"),
           let data = try? Data(contentsOf: url) {
            bundledCityCatalog = try? WaqarCityCatalog(data: data)
            cityCatalog = bundledCityCatalog
        }
        // D243: the panel's extra places before the chosen city is looked up, and its other settings.
        panelReady = true
        applyPanel()
        if let url = Bundle.main.url(forResource: "waqar_location_only_cities", withExtension: "json"),
           let data = try? Data(contentsOf: url) {
            locationOnlyCatalog = try? WaqarCityCatalog(data: data)
            Self.installMoroccoElevation(data: data, catalog: locationOnlyCatalog)
        }
        if let url = Bundle.main.url(forResource: "waqar_location_only_uk_cities", withExtension: "json"),
           let data = try? Data(contentsOf: url) {
            ukLocationOnlyCatalog = try? WaqarCityCatalog(data: data)
        }
        restorePlace()
        recalculate()
        await refreshNotificationAuthorization()
    }

    /// Scene became active: re-read OS permissions, refresh the day, and (automatic mode only) ask
    /// for one city-level fix, at most every 5 minutes.
    func refreshWhenOpened() {
        Task { await reconcileWidgetPrayerConfirmations() }
        locationAuthorization = driver.authorization
        clock = Date()
        if computedDayKey != todayKeyForPlace() { recalculate() } else { scheduleBoundaryRefresh() }
        if locationMode == .automatic, locationAuthorization == .whenInUse || locationAuthorization == .always,
           lastLocationRequest.map({ Date().timeIntervalSince($0) > 300 }) ?? true {
            lastLocationRequest = Date()
            if place == nil {
                placeStatus = .locating
                beginFirstLocationMoment()
            }
            driver.refreshOnAppOpen()
        }
        Task { await refreshNotificationAuthorization() }
        // Design 107: the Ramadan countdown on the Lock Screen, started again for a fresh eight hours.
        WaqarRamadanActivity.shared.follow(self, opened: true)
    }

    // MARK: - Location choices (only after the user's tap)

    /// "تحديد الموقع أثناء الاستخدام" / "السماح بالتحديثات أثناء السفر".
    func chooseLocation(allowAlways: Bool) {
        travelUpdatesWanted = allowAlways
        defaults.set(allowAlways, forKey: Key.travelUpdates)
        driver.travelUpdatesWanted = allowAlways
        setLocationMode(.automatic)
        if place == nil || place?.source == .manualCity { placeStatus = .locating }
        lastLocationRequest = Date()
        if allowAlways { driver.selectedAlways() } else { driver.selectedWhenInUse() }
        if locationAuthorization == .denied || locationAuthorization == .restricted {
            placeStatus = deniedStatus
            firstLocationMoment = nil
        } else if placeStatus == .locating {
            beginFirstLocationMoment()
        }
    }

    /// Back to the phone's own place, with the travel updates as the user last left them.
    func useCurrentLocation() {
        chooseLocation(allowAlways: travelUpdatesWanted && locationAuthorization == .always)
    }

    /// The city follows the phone even while the app is closed: the user's choice, and iOS's permission.
    var travelUpdatesOn: Bool {
        locationMode == .automatic && travelUpdatesWanted && locationAuthorization == .always
    }

    /// Manual city: kept while travelling until the user switches back to automatic.
    func selectCity(_ city: WaqarCity) {
        setLocationMode(.manualCity(id: city.id))
        setPlace(.manual(city, at: Date()), status: .resolved)
        cityChoiceCount += 1
    }

    var manualCity: WaqarCity? {
        if case .manualCity(let id) = locationMode { return cityCatalog?.city(id: id) }
        return nil
    }

    private func setLocationMode(_ mode: WaqarLocationMode) {
        locationMode = mode
        encode(mode, Key.locationMode)
        if mode != .automatic { firstLocationMoment = nil }
        driver.automaticMode = mode == .automatic
        if mode == .automatic, place?.source == .manualCity {
            place = nil
            defaults.removeObject(forKey: Key.lastPlace)
            recalculate()
        }
    }

    private func restorePlace() {
        switch locationMode {
        case .manualCity(let id):
            if let city = cityCatalog?.city(id: id) {
                place = .manual(city, at: Date())
                placeStatus = .resolved
            } else {
                placeStatus = .unavailable(tr("لم نعد نجد المدينة المختارة في القائمة. اختر مدينتك مجددًا."))
            }
        case .automatic:
            if let stored = decode(WaqarResolvedPlace.self, Key.lastPlace), stored.source != .manualCity {
                place = stored
                placeStatus = .lastKnown
                // Found before D237: the first-location moment is not shown again.
                defaults.set(true, forKey: Key.firstPlaceFound)
            }
        }
    }

    private func locationAuthorizationChanged(_ status: WaqarLocationAuthorization) {
        locationAuthorization = status
        guard locationMode == .automatic else { return }
        switch status {
        case .denied, .restricted:
            placeStatus = place == nil ? deniedStatus : .lastKnown
            firstLocationMoment = nil
        case .whenInUse, .always:
            if place == nil {
                placeStatus = .locating
                beginFirstLocationMoment()
            }
        case .notDetermined:
            break
        }
    }

    private var deniedStatus: WaqarPlaceStatus {
        .unavailable(tr("صلاحية الموقع غير مفعّلة. فعّلها من إعدادات iOS أو اختر مدينتك يدويًا."))
    }

    private func locationFailed() {
        guard locationMode == .automatic else { return }
        if place == nil {
            placeStatus = .unavailable(tr("تعذّر تحديد موقعك الآن. حاول لاحقًا أو اختر مدينتك يدويًا."))
            firstLocationMoment = nil
        } else if placeStatus == .locating {
            placeStatus = .lastKnown   // keep the last valid place on a transient error
        }
    }

    private func handleLocation(_ location: CLLocation, event: WaqarLocationEvent) {
        guard let coordinates = WaqarCoordinates(latitude: location.coordinate.latitude,
                                                 longitude: location.coordinate.longitude) else { return }
        let fix = WaqarLocationFix(coordinates: coordinates, timestamp: location.timestamp,
                                   accuracyMeters: location.horizontalAccuracy)
        let decision = policy.decide(authorization: locationAuthorization, event: event,
                                     manualCitySelected: locationMode != .automatic,
                                     previous: lastFix, candidate: fix, now: Date())
        switch decision {
        case .acceptAndRecalculate:
            lastFix = fix
            resolvePlace(for: location)
        case .ignoreSmallChange:
            if placeStatus == .lastKnown || placeStatus == .locating, place != nil { placeStatus = .resolved }
        default:
            if placeStatus == .locating { placeStatus = place == nil ? .notSet : .lastKnown }
            if place == nil { firstLocationMoment = nil }
        }
    }

    /// Apple's geocoder gives the zone and name (needs network); offline, the nearest bundled city
    /// lends its zone. The device's own time zone is never substituted.
    /// D147: Morocco's Maghrib and sunrise depend on the ground's height. The GPS altitude is used
    /// when it is accurate, else the height of the nearest bundled Moroccan place (within 25 km).
    nonisolated private static func installMoroccoElevation(data: Data, catalog: WaqarCityCatalog?) {
        guard let catalog,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let table = json["elevation_m"] as? [String: Double] else { return }
        WaqarAdhanSwiftAdapter.moroccoElevation = { point in
            if let gps = WaqarAdhanSwiftAdapter.moroccoGPSAltitude,
               gps.coordinates.distanceMeters(to: point) < 2000 { return gps.metres }
            guard let near = catalog.nearest(to: point), near.distanceKm <= 25 else { return 0 }
            return table[String(near.city.id)] ?? 0
        }
    }

    private func resolvePlace(for location: CLLocation) {
        let lat = location.coordinate.latitude, lon = location.coordinate.longitude
        if location.verticalAccuracy > 0, location.verticalAccuracy <= 50,
           let point = WaqarCoordinates(latitude: lat, longitude: lon) {
            WaqarAdhanSwiftAdapter.moroccoGPSAltitude = (point, location.altitude)
        }
        let nearby = WaqarCoordinates(latitude: lat, longitude: lon).map { point in
            [cityCatalog, locationOnlyCatalog, ukLocationOnlyCatalog].compactMap { $0 }
                .flatMap { $0.nearby(to: point, withinKm: WaqarTimeZoneResolver.searchRadiusKm) }
                .sorted { $0.distanceKm < $1.distanceKm }
        } ?? []
        // Only a veto against an offline guess near a border, never used as the answer.
        let deviceZone = TimeZone.current
        CLGeocoder().reverseGeocodeLocation(location, preferredLocale: Locale(identifier: WaqarWords.language.code)) { [weak self] places, _ in
            let mark = places?.first
            let zone = mark?.timeZone?.identifier
            let country = mark?.isoCountryCode
            let name = mark?.locality ?? mark?.subAdministrativeArea
            Task { @MainActor [weak self] in
                guard let self, self.locationMode == .automatic else { return }
                let result = WaqarTimeZoneResolver.resolve(latitude: lat, longitude: lon, geocodedTimeZone: zone,
                                                           geocodedCountry: country, geocodedName: name,
                                                           nearbyCities: nearby, deviceTimeZone: deviceZone, now: Date())
                switch result {
                case .resolved(let resolved):
                    self.setPlace(resolved, status: .resolved)
                case .unavailable(let reason):
                    if self.place == nil {
                        self.firstLocationMoment = nil
                        self.placeStatus = .unavailable(reason == .timeZoneAmbiguous
                            ? tr("موقعك قريب من حدود منطقة زمنية أخرى، ولا يمكن التحقق منها دون اتصال. اختر مدينتك يدويًا أو حاول عند توفر الإنترنت.")
                            : tr("تعذّر التحقق من المنطقة الزمنية لموقعك دون اتصال. اختر مدينتك يدويًا أو حاول لاحقًا."))
                    } else {
                        self.placeStatus = .lastKnown
                    }
                }
            }
        }
    }

    private func setPlace(_ newPlace: WaqarResolvedPlace, status: WaqarPlaceStatus) {
        place = newPlace
        placeStatus = status
        if newPlace.source == .manualCity {
            defaults.removeObject(forKey: Key.lastPlace)
            firstLocationMoment = nil
        } else {
            encode(newPlace.roundedForStorage(), Key.lastPlace)   // one record, ~1 km, no history
            defaults.set(true, forKey: Key.firstPlaceFound)
            if case .scanning(let since)? = firstLocationMoment {
                // With Reduce Motion, Home shows the end state at once: no logo, no fade.
                firstLocationMoment = UIAccessibility.isReduceMotionEnabled ? nil
                    : .found(since: since, at: Date(), latitude: newPlace.latitude, longitude: newPlace.longitude,
                             name: newPlace.cityName ?? tr("موقعك الحالي"))
            }
        }
        recalculate()
    }

    // MARK: - D237, D252: the first place

    /// Only the first automatic search ever, once the phone allows the location; travelling never shows it.
    private func beginFirstLocationMoment() {
        guard firstLocationMoment == nil, place == nil, locationMode == .automatic,
              locationAuthorization == .whenInUse || locationAuthorization == .always,
              !defaults.bool(forKey: Key.firstPlaceFound) else { return }
        firstLocationMoment = .scanning(since: Date())
    }

    /// Home calls this when the first-location ground has faded into it.
    func finishFirstLocationMoment() {
        firstLocationMoment = nil
    }

    /// D215: names the place, the waiting notices and the widgets again in the language on screen.
    func languageChanged() {
        errorMessage = nil
        // Before the saved data is read there is nothing to name, and launch plans everything itself.
        guard store != nil else { return }
        if let now = place {
            if now.source == .manualCity {
                if let city = manualCity { place = now.named(city.displayName) }
            } else if let near = now.coordinates.flatMap({ cityCatalog?.nearest(to: $0) }),
                      near.distanceKm <= WaqarTimeZoneResolver.nearestCityNameMaximumKm {
                let renamed = now.named(near.city.displayName)
                place = renamed
                encode(renamed.roundedForStorage(), Key.lastPlace)
            }
        } else if case .unavailable = placeStatus {
            if locationMode != .automatic {
                restorePlace()
            } else if locationAuthorization == .denied || locationAuthorization == .restricted {
                placeStatus = deniedStatus
            } else {
                locationFailed()
            }
        }
        recalculate()
        WidgetCenter.shared.reloadAllTimelines()
        // iOS names the place itself when it is asked again.
        guard locationMode == .automatic, place != nil,
              locationAuthorization == .whenInUse || locationAuthorization == .always else { return }
        lastFix = nil
        lastLocationRequest = Date()
        driver.refreshOnAppOpen()
    }

    // MARK: - Prayer times

    private func todayKeyForPlace(_ now: Date = Date()) -> String? {
        guard let zone = place?.timeZone else { return nil }
        return WaqarPrayerDay.dayString(for: now, timeZone: zone)
    }

    /// Recomputes today and the next two local days in the place's own time zone.
    func recalculate(now: Date = Date()) {
        clock = now
        guard let place, let zone = place.timeZone, let coordinates = place.coordinates else {
            methodResolution = .needsUserChoice(suggested: nil)
            calculationUnavailable = false
            applyDays([], now: now)
            return
        }
        methodResolution = WaqarMethodPolicy.resolve(countryCode: place.countryCode, settings: calculationSettings)
        guard case .resolved(let method, _) = methodResolution else {
            calculationUnavailable = false
            applyDays([], now: now)
            return
        }
        let dates = WaqarPrayerTimeline.localDays(from: now, count: 3, timeZone: zone)
        let results = dates.compactMap {
            calculator.calculate(coordinates: coordinates, date: $0, destinationTimeZone: zone,
                                 cityName: place.cityName, method: method, settings: calculationSettings)
        }
        calculationUnavailable = results.count < dates.count
        highLatitudeApproximation = results.contains { $0.highLatitudeApproximation }
        ramadanIshaRule = results.first?.ramadanIshaRule ?? false
        // D243: the control panel's minutes on top of the calculation, for the screens, notices and widgets.
        let offsets = WaqarPrayerOffsets.current
        applyDays(results.map { offsets.apply($0.day) }, now: now)
    }

    /// Prayer times of any local day, for the calendar leaf on «المزيد» (D25): the computed days when
    /// they cover it, otherwise the same calculation for that date. nil without a place or method.
    func prayerDay(on date: Date) -> WaqarPrayerDay? {
        guard let place, let zone = place.timeZone, let coordinates = place.coordinates,
              case .resolved(let method, _) = methodResolution else { return nil }
        let key = WaqarPrayerDay.dayString(for: date, timeZone: zone)
        if let known = days.first(where: { $0.localDay == key }) { return known }
        guard let noon = WaqarPrayerTimeline.localDays(from: date, count: 1, timeZone: zone).first else { return nil }
        return calculator.calculate(coordinates: coordinates, date: noon, destinationTimeZone: zone,
                                    cityName: place.cityName, method: method, settings: calculationSettings)
            .map { WaqarPrayerOffsets.current.apply($0.day) }
    }

    private func applyDays(_ newDays: [WaqarPrayerDay], now: Date) {
        if newDays.isEmpty {
            highLatitudeApproximation = false
            ramadanIshaRule = false
        }
        days = newDays
        computedDayKey = todayKeyForPlace(now)
        publishWidgetSnapshot()
        scheduleBoundaryRefresh()
        scheduleReschedule()
    }

    /// Wakes once at the next prayer time or local midnight (whichever comes first) instead of
    /// polling, so countdowns never go stale and battery use stays minimal.
    private func scheduleBoundaryRefresh() {
        boundaryTask?.cancel()
        let now = Date()
        var target = WaqarPrayerTimeline.next(in: days, now: now)?.time
        if let zone = place?.timeZone {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = zone
            if let midnight = calendar.nextDate(after: now, matching: DateComponents(hour: 0, minute: 0, second: 0),
                                                matchingPolicy: .nextTime) {
                target = min(target ?? midnight, midnight)
            }
        }
        guard let target else { return }
        let delay = max(1, target.timeIntervalSince(now) + 1)
        boundaryTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.boundaryReached()
        }
    }

    private func boundaryReached() {
        if computedDayKey != todayKeyForPlace() {
            recalculate()
        } else {
            clock = Date()
            publishWidgetSnapshot()
            scheduleBoundaryRefresh()
        }
    }

    var today: WaqarPrayerDay? { WaqarPrayerTimeline.today(in: days, now: Date()) }

    /// Next prayer from computed days only; nil when no verified schedule exists.
    var upcoming: (prayer: WaqarPrayer, time: Date)? { WaqarPrayerTimeline.next(in: days, now: Date()) }

    var upcomingPrayer: (name: String, time: Date)? {
        upcoming.map { ($0.prayer.arabicName, $0.time) }
    }

    /// Display name of the prayer location ("موقعك الحالي" when the name is not reliable).
    var city: String? {
        guard let place else { return nil }
        return place.cityName ?? tr("موقعك الحالي")
    }

    var currentTimeZone: TimeZone { place?.timeZone ?? .current }

    func setCalculationMethod(_ method: WaqarCalculationMethod?) {
        calculationSettings.method = method
        saveCalculationSettings()
    }

    func setAsrMethod(_ asr: WaqarAsrMethod) {
        calculationSettings.asr = asr
        saveCalculationSettings()
    }

    func setHighLatitudeRule(_ rule: WaqarHighLatitudeRule) {
        calculationSettings.highLatitude = rule
        saveCalculationSettings()
    }

    private func saveCalculationSettings() {
        encode(calculationSettings, Key.calculation)
        recalculate()
    }

    // MARK: - Local state (Quran, khatma, tracker, adhkar)

    var todayKey: String { WaqarDayKey.make(Date(), timeZone: currentTimeZone) }
    var confirmedPages: Int { savedState.khatma.count }
    var khatmaFraction: Double { savedState.khatma.fraction }
    var lastReadPage: Int? { savedState.readingPosition?.pageNumber }
    var readingPosition: WaqarQuranReadingPosition? { savedState.readingPosition }
    var bookmarks: [WaqarQuranBookmark] { savedState.bookmarks }
    var performedTodayCount: Int { savedState.prayers.performedCount(day: todayKey) }

    func prayerPerformed(_ prayer: WaqarPrayer) -> Bool {
        savedState.prayers.wasPerformed(prayer: prayer.rawValue, day: todayKey)
    }

    func dayTimeEntries() -> [WaqarDayTimeEntry] {
        var performed = Set<WaqarPrayer>()
        for prayer in WaqarPrayer.allCases where prayerPerformed(prayer) { performed.insert(prayer) }
        return WaqarDayTimeEntry.entries(day: today, next: upcoming?.prayer, performed: { performed.contains($0) })
    }

    func isKhatmaConfirmed(page: Int) -> Bool { savedState.khatma.isConfirmed(page: page) }

    func undoKhatma(page: Int) async {
        guard let store else { return }
        do {
            _ = try await store.undoKhatmaPage(page)
            savedState = await store.snapshot()
            publishWidgetSnapshot()
        } catch { errorMessage = tr("تعذّر حفظ تقدم الختمة.") }
    }

    /// Saves the reading anchor as a verse (surah, ayah, page). Layout changes re-anchor at the
    /// verse, so `scrollAnchor` stays 0 (no pixel offsets are stored). Never touches khatma.
    func saveReadingPosition(surah: Int, ayah: Int, page: Int) async {
        guard let store else { return }
        if let current = savedState.readingPosition,
           current.surahNumber == surah, current.ayahNumber == ayah, current.pageNumber == page { return }
        do {
            try await store.saveReadingPosition(WaqarQuranReadingPosition(surahNumber: surah, ayahNumber: ayah,
                                                                          pageNumber: page, scrollAnchor: 0,
                                                                          updatedAt: .now))
            savedState = await store.snapshot()
            publishWidgetSnapshot()
            scheduleReschedule()   // the daily-Quran reminder names the resume point
        } catch { errorMessage = tr("تعذّر حفظ موضع القراءة.") }
    }

    func addBookmark(label: String, surah: Int, ayah: Int, page: Int) async {
        guard let store else { return }
        if savedState.bookmarks.contains(where: { $0.position.surahNumber == surah && $0.position.ayahNumber == ayah }) { return }
        do {
            _ = try await store.addBookmark(label: label,
                                            position: WaqarQuranReadingPosition(surahNumber: surah, ayahNumber: ayah,
                                                                                pageNumber: page, scrollAnchor: 0,
                                                                                updatedAt: .now))
            savedState = await store.snapshot()
        } catch { errorMessage = tr("تعذّر حفظ العلامة المرجعية.") }
    }

    func isBookmarked(surah: Int, ayah: Int) -> Bool {
        savedState.bookmarks.contains { $0.position.surahNumber == surah && $0.position.ayahNumber == ayah }
    }

    /// The bookmark button: a verse without a bookmark gets one, and a bookmarked verse loses it.
    func toggleBookmark(label: String, surah: Int, ayah: Int, page: Int) async {
        if let saved = savedState.bookmarks.first(where: { $0.position.surahNumber == surah && $0.position.ayahNumber == ayah }) {
            await removeBookmark(saved.id)
        } else {
            await addBookmark(label: label, surah: surah, ayah: ayah, page: page)
        }
    }

    /// Today's count for an approved dhikr (morning/evening buckets reset at local midnight).
    func adhkarCount(id: String, period: WaqarAdhkarPeriod) -> Int {
        savedState.adhkar.value(for: id, period: period, day: todayKey)
    }

    /// One deliberate tap = one increment, capped at the approved repetition count.
    func incrementAdhkar(id: String, period: WaqarAdhkarPeriod, target: Int) async {
        guard let store, adhkarCount(id: id, period: period) < target else { return }
        do {
            try await store.incrementAdhkar(id: id, period: period, targetRepetitions: target,
                                            at: .now, timeZone: currentTimeZone)
            savedState = await store.snapshot()
        } catch { errorMessage = tr("تعذّر حفظ عدّاد الذكر.") }
    }

    func removeBookmark(_ id: UUID) async {
        guard let store else { return }
        do {
            try await store.removeBookmark(id: id)
            savedState = await store.snapshot()
        } catch { errorMessage = tr("تعذّر حذف العلامة المرجعية.") }
    }

    /// Takes back a removal: the same bookmark in its old place.
    func restoreBookmark(_ bookmark: WaqarQuranBookmark, at index: Int) async {
        guard let store else { return }
        do {
            try await store.restoreBookmark(bookmark, at: index)
            savedState = await store.snapshot()
        } catch { errorMessage = tr("تعذّر حفظ العلامة المرجعية.") }
    }

    /// Performed only (أُدّيت); never for sunrise, which is not a prayer.
    func setPrayerPerformed(_ yes: Bool, prayer: WaqarPrayer) async {
        guard let store, let id = WaqarPrayerID(rawValue: prayer.rawValue) else { return }
        do {
            try await store.setPrayerPerformed(yes, prayer: id, at: .now, timeZone: currentTimeZone)
            savedState = await store.snapshot()
            if !yes {
                WaqarWidgetPrayerActions.cancel(prayerName: prayer.arabicName, localDay: todayKey,
                                                from: UserDefaults(suiteName: WaqarWidgetStorage.appGroup))
            }
            publishWidgetSnapshot()
        } catch { errorMessage = tr("تعذّر حفظ حالة الصلاة.") }
    }

    func confirmKhatma(page: Int) async {
        guard let store else { return }
        do {
            _ = try await store.confirmKhatmaPage(page)
            savedState = await store.snapshot()
            publishWidgetSnapshot()
        } catch { errorMessage = tr("تعذّر حفظ تقدم الختمة.") }
    }

    // MARK: - Notifications

    /// F1: the real OS permission, never a stored Boolean. F2: the first grant enables adhan only.
    func refreshNotificationAuthorization() async {
        let status = await notifications.currentAuthorization()
        notificationAuthorization = status
        let saved = savedKinds()
        if let kinds = WaqarReminderDefaults.kindsAfterAuthorizationCheck(saved: saved, authorization: status) {
            // D267: the panel's own first kinds, for someone who has chosen none yet.
            let first = saved == nil ? WaqarPanelDefaults.firstNotices(WaqarPanel.shared.config.value(WaqarPanelDefaults.key)) : nil
            saveKinds(first.map { Set($0.compactMap(WaqarNoticeKind.init(rawValue:))) } ?? kinds)
        }
        scheduleReschedule()
    }

    /// Asks iOS only when it has never asked; afterwards the UI offers iOS Settings.
    func requestNotificationPermission() async {
        guard notificationAuthorization == .notDetermined else { return }
        do { _ = try await notifications.requestOSPermissionFromUserAction() }
        catch { errorMessage = tr("تعذّر طلب إذن الإشعارات.") }
        await refreshNotificationAuthorization()
    }

    func toggleNotice(_ kind: WaqarNoticeKind) {
        var kinds = enabledNoticeKinds
        if kinds.contains(kind) { kinds.remove(kind) } else { kinds.insert(kind) }
        saveKinds(kinds)
        scheduleReschedule()
    }

    func setIqamaRule(_ rule: WaqarIqamaRule?, for prayer: WaqarPrayer) {
        if let rule, rule.isValid { iqamaRules[prayer] = rule } else { iqamaRules[prayer] = nil }
        encode(Dictionary(uniqueKeysWithValues: iqamaRules.map { ($0.key.rawValue, $0.value) }), Key.iqama)
        scheduleReschedule()
    }

    func setReminderOptions(_ options: WaqarReminderOptions) {
        reminderOptions = options
        encode(options, Key.options)
        scheduleReschedule()
    }

    /// Iftar reminders only on days the user marks as fasting days (never every day of the year).
    func setFasting(_ fasting: Bool, onLocalDay key: String) {
        if fasting { fastingDays.insert(key) } else { fastingDays.remove(key) }
        let keep = fastingDays.filter { $0 >= (todayKeyForPlace() ?? todayKey) }   // drop past days
        fastingDays = keep
        defaults.set(keep.sorted(), forKey: Key.fasting)
        scheduleReschedule()
    }

    /// The local day keys (prayer location's zone) for today and tomorrow.
    var fastingCandidateDays: [String] {
        WaqarPrayerTimeline.localDays(from: Date(), count: 2, timeZone: currentTimeZone)
            .map { WaqarPrayerDay.dayString(for: $0, timeZone: currentTimeZone) }
    }

    private func savedKinds() -> Set<WaqarNoticeKind>? {
        guard let raw = defaults.stringArray(forKey: Key.enabledKinds) else { return nil }
        return Set(raw.compactMap(WaqarNoticeKind.init(rawValue:)))
    }

    private func saveKinds(_ kinds: Set<WaqarNoticeKind>) {
        enabledNoticeKinds = kinds
        defaults.set(kinds.map(\.rawValue).sorted(), forKey: Key.enabledKinds)
    }

    /// Coalesces bursts of changes into one replan.
    private func scheduleReschedule() {
        rescheduleTask?.cancel()
        rescheduleTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            await self?.rescheduleNotifications()
        }
    }

    /// D242: the sound the adhan notices play now: the chosen one when it is offered, otherwise «الأذان الأول»
    /// until it is ready again (hidden, removed or still downloading); the choice itself is kept.
    var adhanSound: WaqarAdhanChoice { WaqarAdhanSounds.shared.resolve(adhanSoundID) }

    /// Saves the adhan sound and reschedules, so pending adhan notices carry the new sound.
    func setAdhanSound(_ sound: WaqarAdhanChoice) {
        guard sound.id != adhanSoundID else { return }
        adhanSoundID = sound.id
        defaults.set(sound.id, forKey: Key.adhanSound)
        Task { await rescheduleNotifications() }
    }

    /// D242: the panel's sound list changed (or a recording finished downloading): the pages name the sound again,
    /// and the waiting adhan notices are planned again when the sound they should play is not the one they carry.
    func adhanSoundsChanged() {
        objectWillChange.send()
        // Before the saved data is read there is nothing planned, and launch plans everything itself.
        guard store != nil, adhanSound != scheduledAdhanSound else { return }
        scheduleReschedule()
    }

    /// D242: the owner's words changed while the app is open. The pages that watch the session draw them again,
    /// and the waiting notices and the widgets take them, as after a new language but without asking iOS for the
    /// place again.
    func wordsChanged() {
        objectWillChange.send()
        guard store != nil else { return }
        recalculate()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// D243 (C): the control panel's reminders, prayer offsets, Umrah points, cities, colours and widget, at launch
    /// and each time the panel changes while the app is open. Only the keys that changed do anything; the open
    /// pages stay where they are.
    func applyPanel() {
        guard panelReady else { return }
        let config = WaqarPanel.shared.config
        func changed(_ key: String) -> Bool {
            let now = config.raw[key]
            if let before = appliedPanel[key], before == now { return false }
            appliedPanel.updateValue(now, forKey: key)
            return true
        }
        var redraw = false
        if changed(WaqarPanelCities.extraKey) {
            var countries: [String: (arabic: String, english: String)] = [:]
            for city in bundledCityCatalog?.cities ?? [] where countries[city.countryCode] == nil {
                countries[city.countryCode] = (city.countryArabic, city.countryEnglish)
            }
            let extra = WaqarPanelCities.extra(config.value(WaqarPanelCities.extraKey)) { countries[$0] }
            cityCatalog = bundledCityCatalog?.adding(extra)
            redraw = true
            // A chosen extra place that was missing is back.
            if store != nil, manualCity != nil, place == nil, case .unavailable = placeStatus {
                restorePlace()
                recalculate()
            }
        }
        if changed(WaqarPanelCities.quickKey) { redraw = true }
        if changed(WaqarUmrahPoints.key) {
            WaqarHaram.points = WaqarUmrahPoints.decode(config.value(WaqarUmrahPoints.key), own: WaqarHaram.ownPoints)
        }
        if changed(WaqarPanelColors.key) {
            let colors = WaqarPanelColors.decode(config.value(WaqarPanelColors.key))
            if colors != WaqarPanelColors.shown { panelLook += 1 }
            WaqarPanelColors.show(colors)
            // The widgets follow on their next refresh.
            if WaqarPanelColors.save(colors, to: UserDefaults(suiteName: WaqarWidgetStorage.appGroup)) {
                WidgetCenter.shared.reloadAllTimelines()
            }
        }
        if changed(WaqarPanelWidgetContent.key) {
            let content = WaqarPanelWidgetContent.decode(config.value(WaqarPanelWidgetContent.key))
            Task { await WaqarPanelWidgetPublisher.publish(content) }
        }
        let offsets = changed(WaqarPrayerOffsets.key)
        let reminders = changed(WaqarPanelReminders.key)
        let custom = changed(WaqarCustomReminders.key)
        if offsets || reminders || custom { redraw = true }
        if redraw { objectWillChange.send() }
        // Before the saved data is read nothing is planned or shown, and launch does both itself.
        guard store != nil else { return }
        if offsets, place != nil {
            recalculate()   // the times, the notices and the widgets
        } else if reminders || custom {
            scheduleReschedule()
        }
    }

    /// The preferences every plan is built from: the scheduled one and the one the notifications
    /// screen shows, so both always agree.
    private func reminderPreferences() -> WaqarReminderPreferences {
        // D243: the control panel's defaults where the person never chose, and its texts.
        let reminderOptions = self.reminderOptions.shown
        var prefs = WaqarReminderPreferences()
        prefs.panelTexts = WaqarPanelReminders.current.texts
        // D32: «أذكار بعد الصلاة» is no longer offered or sent, even if it was turned on before,
        // and the adhan and iftar texts leave the city out.
        prefs.enabledKinds = enabledNoticeKinds.subtracting([.afterPrayer])
        prefs.includeCityName = false
        prefs.preAdhanMinutes = reminderOptions.minutesBeforeAdhan
        prefs.preAdhanMinutesByPrayer = Dictionary(uniqueKeysWithValues: (reminderOptions.minutesBeforeByPrayer ?? [:])
            .compactMap { key, value in WaqarPrayer(rawValue: key).map { ($0, value) } })
        prefs.afterAdhanMinutes = reminderOptions.minutesAfterAdhan
        prefs.iqamaRules = iqamaRules
        // D191: the times the settings sheets show (8:00 and 11:00) until one is changed. Before,
        // nothing was scheduled for these two until the time picker was touched.
        prefs.dailyQuranHour = reminderOptions.dailyQuranHour ?? 8
        prefs.dailyQuranMinute = reminderOptions.dailyQuranMinute ?? 0
        prefs.fridayHour = reminderOptions.fridayHour ?? 11
        prefs.fridayMinute = reminderOptions.fridayMinute ?? 0
        if let m = reminderOptions.morningAdhkarMinutesAfterFajr { prefs.morningAdhkarMinutesAfterFajr = m }
        if let m = reminderOptions.eveningAdhkarMinutesAfterAsr { prefs.eveningAdhkarMinutesAfterAsr = m }
        if let m = reminderOptions.lastThirdMinutesAfterStart { prefs.lastThirdMinutesAfterStart = m }
        prefs.iftarEligibleLocalDays = fastingDays
        if let position = readingPosition, let name = surahName(position.surahNumber) {
            prefs.quranResume = WaqarQuranResume(surah: name, page: position.pageNumber)
        }
        return prefs
    }

    /// D128: the notices the current settings will send, soonest first, from the same planner as
    /// the scheduled ones (nothing guessed). Empty without a verified schedule.
    func plannedNotices(now: Date = Date()) -> [WaqarPlannedNotice] {
        guard !days.isEmpty else { return [] }
        return WaqarNoticePlanner().plan(days: days, preferences: reminderPreferences(),
                                         notificationsAuthorized: true, now: now)
            .filter { $0.date > now }
            .sorted { $0.date < $1.date }
    }

    /// Replaces WAQAR's pending notifications with a plan built from verified, current days only.
    /// Without permission or without a verified schedule, every pending WAQAR reminder is removed.
    func rescheduleNotifications() async {
        // D243: the panel's own reminders wait on their own, without a place.
        await WaqarCustomReminderNotices.shared.replace(allowed: notificationAuthorization.allowsScheduling)
        guard notificationAuthorization.allowsScheduling, let zone = place?.timeZone, !days.isEmpty else {
            await notifications.removeWaqarPending()
            scheduledNoticeCount = 0
            scheduledAdhanSound = nil
            return
        }
        let prefs = reminderPreferences()
        let plan = WaqarNoticePlanner().plan(days: days, preferences: prefs, notificationsAuthorized: true, now: Date())
        let sound = adhanSound
        do {
            scheduledNoticeCount = try await notifications.replacePlan(plan, zone: zone, adhanSound: sound)
            scheduledAdhanSound = sound
        } catch { errorMessage = tr("تعذّرت إعادة جدولة الإشعارات.") }
    }

    // MARK: - Widgets and persistence helpers

    /// The AppIntent persists a receipt in the shared App Group before returning. The app owns
    /// the private local-state actor, so it commits receipts on launch/foreground and ACKs only
    /// after the actor's atomic write succeeds. Failed writes remain queued for another attempt.
    private func reconcileWidgetPrayerConfirmations() async {
        guard let store,
              let defaults = UserDefaults(suiteName: WaqarWidgetStorage.appGroup)
        else { return }
        let pending = WaqarWidgetPrayerActions.pending(from: defaults)
        guard !pending.isEmpty else { return }
        var committed: [WaqarWidgetPrayerReceipt] = []
        for receipt in pending {
            guard let zone = TimeZone(identifier: receipt.timeZoneIdentifier),
                  let prayer = WaqarPrayer.allCases.first(where: { $0.arabicName == receipt.prayerName }),
                  let id = WaqarPrayerID(rawValue: prayer.rawValue),
                  WaqarWidgetTimeline.dayString(receipt.confirmedAt, timeZone: zone) == receipt.localDay
            else { continue }
            do {
                try await store.setPrayerPerformed(true, prayer: id, at: receipt.confirmedAt,
                                                   timeZone: zone)
                committed.append(receipt)
            } catch {
                errorMessage = tr("تعذّر مزامنة تأكيد الصلاة من الويدجت؛ سيُعاد المحاولة عند فتح وقار.")
            }
        }
        guard !committed.isEmpty else { return }
        WaqarWidgetPrayerActions.acknowledge(committed, from: defaults)
        savedState = await store.snapshot()
        // On first launch recalculate() publishes after the place has been restored.
        if place != nil { publishWidgetSnapshot() }
    }

    /// Writes the App Group snapshot for the ten widgets (Phase 07) and reloads their timelines,
    /// but only when the content changed, to stay inside WidgetKit's refresh budget.
    private func publishWidgetSnapshot() {
        let performed = Set(WaqarPrayer.allCases.filter { prayerPerformed($0) })
        let snapshot = WaqarWidgetSnapshotBuilder.build(now: Date(), days: days, timeZone: currentTimeZone, city: city,
                                                        performedToday: performed, readingPosition: readingPosition,
                                                        surahName: readingPosition.flatMap { surahName($0.surahNumber) },
                                                        khatmaPagesConfirmed: confirmedPages,
                                                        adhkarReleased: WaqarContentCatalogs.hasReleasedAdhkar,
                                                        dailyTexts: WaqarDailyContent.widgetTexts(
                                                            now: Date(), timeZone: currentTimeZone, verse: verseText,
                                                            surahName: surahName, adhkar: WaqarContentCatalogs.sharedAdhkar),
                                                        hijriDayOffset: WaqarHijriCalendar.savedOffset,
                                                        ayahText: readingPosition.flatMap {
                                                            verseText(WaqarVerseKey(surah: $0.surahNumber, ayah: $0.ayahNumber))?.uthmaniText
                                                        },
                                                        adhkarOpeners: WaqarDailyContent.adhkarOpeners(
                                                            adhkar: WaqarContentCatalogs.sharedAdhkar,
                                                            verifiedQuranCorpus: verseText(WaqarVerseKey(surah: 1, ayah: 1)) != nil),
                                                        widgetAdhkar: WaqarDailyContent.widgetAdhkar(
                                                            adhkar: WaqarContentCatalogs.sharedAdhkar,
                                                            verifiedQuranCorpus: verseText(WaqarVerseKey(surah: 1, ayah: 1)) != nil))
        // D185: whenever the app republishes, the Lock Screen adhkar control asks for its symbol again.
        if #available(iOS 18.0, *) { ControlCenter.shared.reloadControls(ofKind: "waqar.control.adhkar") }
        // Design 107: the Ramadan countdown follows each prayer time while the app runs.
        WaqarRamadanActivity.shared.follow(self)
        // D260 phase 2: «القبلة» in a look saved on «الويدجت» draws the Qibla's bearing from the prayer location.
        let qibla = place.flatMap { WaqarQiblaBearing.bearing(latitude: $0.latitude, longitude: $0.longitude) }
        if WaqarWidgetQibla.save(qibla, to: UserDefaults(suiteName: WaqarWidgetStorage.appGroup)) {
            WidgetCenter.shared.reloadTimelines(ofKind: WaqarWidgetType.qibla.rawValue)
        }
        guard !WaqarWidgetSnapshotBuilder.sameContent(lastWidgetSnapshot, snapshot) else { return }
        if WaqarWidgetStorage.save(snapshot, to: UserDefaults(suiteName: WaqarWidgetStorage.appGroup)) {
            lastWidgetSnapshot = snapshot
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private func decode<T: Decodable>(_ type: T.Type, _ key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    private func encode<T: Encodable>(_ value: T, _ key: String) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }
}
