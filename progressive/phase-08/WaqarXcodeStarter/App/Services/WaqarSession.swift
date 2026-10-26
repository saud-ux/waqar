import Foundation
import CoreLocation
import Combine
import WidgetKit
import WaqarLocalStateCore
import WaqarPrayerCore
import WaqarPresentationCore

@MainActor
final class WaqarSession: ObservableObject {
    @Published private(set) var savedState = WaqarLocalState()
    @Published private(set) var days: [WaqarPrayerDay] = []
    @Published private(set) var city: String?
    @Published private(set) var errorMessage: String?
    @Published private(set) var locationPermission: CLAuthorizationStatus = .notDetermined
    @Published private(set) var enabledNoticeKinds: Set<WaqarNoticeKind> = []
    @Published private(set) var notificationPermissionGranted = false

    private var store: WaqarLocalStateStore?
    private let driver = WaqarLocationDriver()
    private let calculator = WaqarAdhanSwiftAdapter()
    private let notifications = WaqarLocalNotificationAdapter()
    private var currentCoordinate: WaqarCoordinates?
    private var prayerTimeZone: TimeZone?

    init() {
        let raw = UserDefaults.standard.stringArray(forKey: "waqar.reminders.enabled") ?? []
        enabledNoticeKinds = Set(raw.compactMap(WaqarNoticeKind.init(rawValue:)))
        driver.onAuthorization = { [weak self] status in self?.locationPermission = status }
        driver.onLocation = { [weak self] location, _ in
            self?.handleLocation(location)
        }
    }

    func loadPersistedData() async {
        guard store == nil else { return }
        do {
            let directory = try WaqarLocalStateStore.defaultStorageDirectory()
            let newStore = try WaqarLocalStateStore(directory: directory)
            store = newStore
            savedState = await newStore.snapshot()
            if await newStore.recoveryNotice != nil {
                errorMessage = "استُعيدت بيانات الحفظ الافتراضية، واحتُفظ بنسخة من الملف التالف للمراجعة."
            }
            publishWidgetSnapshot()
        } catch {
            errorMessage = "تعذّر فتح بياناتك المحلية. لم تُحذف البيانات."
        }
    }

    func refreshWhenOpened() {
        driver.refreshOnAppOpen() // No OS prompt without user's choice.
    }
    func chooseLocation(allowAlways: Bool) {
        if allowAlways { driver.selectedAlways() }
        else { driver.selectedWhenInUse() }
    }

    private func handleLocation(_ location: CLLocation) {
        guard let coord = WaqarCoordinates(latitude: location.coordinate.latitude,
                                           longitude: location.coordinate.longitude) else { return }
        currentCoordinate = coord
        CLGeocoder().reverseGeocodeLocation(location) { [weak self] places, _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                guard let zone = places?.first?.timeZone else {
                    self.errorMessage = "تعذّر التحقق من المنطقة الزمنية. حدّد مدينة يدويًا عند استكمال إعدادات المدن."
                    self.days = []
                    self.publishWidgetSnapshot()
                    return
                }
                self.prayerTimeZone = zone
                self.city = places?.first?.locality ?? places?.first?.administrativeArea
                self.updatePrayerDays()
            }
        }
    }

    private func updatePrayerDays() {
        guard let coordinate = currentCoordinate, let zone = prayerTimeZone else { return }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let now = Date()
        // Ramadan status has NOT been verified. Do not apply a guessed Ramadan adjustment.
        let computed = (0...2).compactMap { increment -> WaqarPrayerDay? in
            guard let day = calendar.date(byAdding: .day, value: increment, to: now) else { return nil }
            return calculator.calculate(coordinates: coordinate, date: day,
                                        destinationTimeZone: zone, cityName: city,
                                        verifiedRamadanDay: false)
        }
        days = computed
        publishWidgetSnapshot()
        Task { await rescheduleNotifications() }
    }

    var today: WaqarPrayerDay? {
        guard let tz = prayerTimeZone else { return nil }
        let key = WaqarPrayerDay.dayString(for: Date(), timeZone: tz)
        return days.first { $0.localDay == key }
    }

    /// Next prayer from computed days only; nil when no verified schedule exists.
    var upcoming: (prayer: WaqarPrayer, time: Date)? {
        for day in days {
            for prayer in WaqarPrayer.allCases {
                if let t = day.times[prayer], t > Date() { return (prayer, t) }
            }
        }
        return nil
    }

    var upcomingPrayer: (name: String, time: Date)? {
        upcoming.map { ($0.prayer.arabicName, $0.time) }
    }

    var currentTimeZone: TimeZone { prayerTimeZone ?? .current }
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
        } catch { errorMessage = "تعذّر حفظ تقدم الختمة." }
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
        } catch { errorMessage = "تعذّر حفظ موضع القراءة." }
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
        } catch { errorMessage = "تعذّر حفظ العلامة المرجعية." }
    }

    func isBookmarked(surah: Int, ayah: Int) -> Bool {
        savedState.bookmarks.contains { $0.position.surahNumber == surah && $0.position.ayahNumber == ayah }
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
        } catch { errorMessage = "تعذّر حفظ عدّاد الذكر." }
    }

    func removeBookmark(_ id: UUID) async {
        guard let store else { return }
        do {
            try await store.removeBookmark(id: id)
            savedState = await store.snapshot()
        } catch { errorMessage = "تعذّر حذف العلامة المرجعية." }
    }
    func setPrayerPerformed(_ yes: Bool, prayer: WaqarPrayer) async {
        guard let store, let id = WaqarPrayerID(rawValue: prayer.rawValue) else { return }
        do {
            try await store.setPrayerPerformed(yes, prayer: id, at: .now, timeZone: currentTimeZone)
            savedState = await store.snapshot()
            publishWidgetSnapshot()
        } catch { errorMessage = "تعذّر حفظ حالة الصلاة." }
    }
    func confirmKhatma(page: Int) async {
        guard let store else { return }
        do {
            _ = try await store.confirmKhatmaPage(page)
            savedState = await store.snapshot()
            publishWidgetSnapshot()
        } catch { errorMessage = "تعذّر حفظ تقدم الختمة." }
    }
    func toggleNotice(_ kind: WaqarNoticeKind) {
        if enabledNoticeKinds.contains(kind) { enabledNoticeKinds.remove(kind) }
        else { enabledNoticeKinds.insert(kind) }
        UserDefaults.standard.set(enabledNoticeKinds.map(\.rawValue).sorted(), forKey: "waqar.reminders.enabled")
        Task { await rescheduleNotifications() }
    }
    func requestNotificationPermission() async {
        do {
            notificationPermissionGranted = try await notifications.requestOSPermissionFromUserAction()
            await rescheduleNotifications()
        } catch { errorMessage = "تعذّر طلب إذن الإشعارات." }
    }
    func rescheduleNotifications() async {
        guard let zone = prayerTimeZone, !days.isEmpty, notificationPermissionGranted else { return }
        var prefs = WaqarReminderPreferences()
        prefs.enabledKinds = enabledNoticeKinds
        // No default iqama offset, no assumed Ramadan dates, no default forced reminders.
        // Other schedule settings must be explicitly configured in Settings first.
        let plan = WaqarNoticePlanner().plan(days: days, preferences: prefs,
                                             notificationsAuthorized: true, now: .now)
        do { try await notifications.replacePlan(plan, zone: zone) }
        catch { errorMessage = "تعذّرت إعادة جدولة الإشعارات." }
    }

    private func publishWidgetSnapshot() {
        let next = upcomingPrayer
        let snapshot = WaqarWidgetSnapshot(savedAt: .now, city: city,
                                           nextPrayerArabicName: next?.name,
                                           nextPrayerDate: next?.time,
                                           prayerTimes: WaqarPrayer.allCases.compactMap { p in
                                               today?.times[p].map { WaqarPrayerWidgetTime(name: p.arabicName, time: $0) }
                                           },
                                           quranPage: lastReadPage,
                                           khatmaPagesConfirmed: confirmedPages)
        if WaqarWidgetStorage.save(snapshot, to: UserDefaults(suiteName: WaqarWidgetStorage.appGroup)) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
