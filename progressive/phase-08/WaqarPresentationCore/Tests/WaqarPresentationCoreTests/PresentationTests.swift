import XCTest
@testable import WaqarPresentationCore

final class PresentationTests: XCTestCase {
    func testWidgetDeepLinksOpenTheirTabs() {
        XCTAssertEqual(WaqarTab.forDeepLink(URL(string: "waqar://quran")!), .quran)
        XCTAssertEqual(WaqarTab.forDeepLink(URL(string: "waqar://adhkar")!), .adhkar)
        XCTAssertEqual(WaqarTab.forDeepLink(URL(string: "waqar://prayer")!), .home, "prayer times live on Home (D23)")
        XCTAssertEqual(WaqarTab.forDeepLink(URL(string: "waqar://qibla")!), .qibla)
    }
    func testUnknownWaqarHostFallsBackToHome() {
        XCTAssertEqual(WaqarTab.forDeepLink(URL(string: "waqar://unknown")!), .home)
        XCTAssertEqual(WaqarTab.forDeepLink(URL(string: "waqar:")!), .home)
    }
    func testForeignSchemesAreIgnored() {
        XCTAssertNil(WaqarTab.forDeepLink(URL(string: "https://quran")!))
        XCTAssertNil(WaqarTab.forDeepLink(URL(string: "mailto:quran@example.org")!))
    }
    func testArabicIndicDigits() {
        XCTAssertEqual(WaqarArabic.digits(0), "0")
        XCTAssertEqual(WaqarArabic.digits(604), "604")
        XCTAssertEqual(WaqarArabic.digits(1234567890), "1234567890")
        XCTAssertEqual(WaqarArabic.digits("الصفحة 12 من 604"), "الصفحة 12 من 604")
        XCTAssertEqual(WaqarArabic.digits("waqar://quran"), "waqar://quran", "non-digits unchanged")
    }
    func testArabicPercent() {
        XCTAssertEqual(WaqarArabic.percent(0.28), "28%")
        XCTAssertEqual(WaqarArabic.percent(0), "0%")
        XCTAssertEqual(WaqarArabic.percent(1.7), "100%")
        XCTAssertEqual(WaqarArabic.percent(.nan), "0%")
    }
    func testWesternDigitsForHomeNumbers() {
        XCTAssertEqual(WaqarArabic.westernDigits("٢٨٪"), "28%")
        XCTAssertEqual(WaqarArabic.westernDigits("٤:٥٠ ص"), "4:50 ص")
        XCTAssertEqual(WaqarArabic.westernDigits("أقل من ١٪"), "أقل من 1%")
        XCTAssertEqual(WaqarArabic.westernDigits(WaqarArabic.digits(1234567890)), "1234567890")
        XCTAssertEqual(WaqarArabic.westernDigits("—"), "—", "non-digits unchanged")
    }
    func testCountdownClockMatchesTimerLayout() {
        XCTAssertEqual(WaqarArabic.countdownClock(1514), "25:14")
        XCTAssertEqual(WaqarArabic.countdownClock(5114), "1:25:14")
        XCTAssertEqual(WaqarArabic.countdownClock(36_000), "10:00:00")
        XCTAssertEqual(WaqarArabic.countdownClock(3599), "59:59")
        XCTAssertEqual(WaqarArabic.countdownClock(5), "0:05")
        XCTAssertEqual(WaqarArabic.countdownClock(-3), "0:00", "past target shows zero")
    }
    func testKhatmaProgressPercentIsTruthfulAtEveryStage() {
        XCTAssertEqual(WaqarArabic.progressPercent(0), "0%", "start: nothing confirmed")
        XCTAssertEqual(WaqarArabic.progressPercent(1.0 / 604), "أقل من 1%", "one page is not shown as zero")
        XCTAssertEqual(WaqarArabic.progressPercent(6.0 / 604), "أقل من 1%")
        XCTAssertEqual(WaqarArabic.progressPercent(7.0 / 604), "1%")
        XCTAssertEqual(WaqarArabic.progressPercent(302.0 / 604), "50%", "middle")
        XCTAssertEqual(WaqarArabic.progressPercent(603.0 / 604), "99%", "never rounds up to complete")
        XCTAssertEqual(WaqarArabic.progressPercent(1), "100%", "complete")
        XCTAssertEqual(WaqarArabic.progressPercent(.nan), "0%")
    }
    func testArabicCountedNounAgreement() {
        XCTAssertEqual(WaqarArabic.pages(1), "صفحة واحدة")
        XCTAssertEqual(WaqarArabic.pages(2), "صفحتان")
        XCTAssertEqual(WaqarArabic.pages(3), "3 صفحات")
        XCTAssertEqual(WaqarArabic.pages(10), "10 صفحات")
        XCTAssertEqual(WaqarArabic.pages(11), "11 صفحة")
        XCTAssertEqual(WaqarArabic.pages(100), "100 صفحة")
        XCTAssertEqual(WaqarArabic.pages(604), "604 صفحات")
        XCTAssertEqual(WaqarArabic.pages(0), "0 صفحة")
    }
    func testRelativePrayerTimeAheadAndPassed() {
        XCTAssertEqual(WaqarArabic.relativeTime(seconds: 2 * 3600 + 15 * 60), "بعد ساعتين و15 دقيقة")
        XCTAssertEqual(WaqarArabic.relativeTime(seconds: -(3 * 3600 + 5 * 60 + 59)), "منذ 3 ساعات و5 دقائق",
                       "seconds are dropped, never rounded up")
        XCTAssertEqual(WaqarArabic.relativeTime(seconds: 3600), "بعد ساعة")
        XCTAssertEqual(WaqarArabic.relativeTime(seconds: 3600 + 60), "بعد ساعة ودقيقة")
        XCTAssertEqual(WaqarArabic.relativeTime(seconds: -(3600 + 120)), "منذ ساعة ودقيقتين")
        XCTAssertEqual(WaqarArabic.relativeTime(seconds: 11 * 3600), "بعد 11 ساعة")
        XCTAssertEqual(WaqarArabic.relativeTime(seconds: -(18 * 3600 + 40 * 60)), "منذ 18 ساعة و40 دقيقة")
        XCTAssertEqual(WaqarArabic.relativeTime(seconds: 10 * 60), "بعد 10 دقائق")
        XCTAssertEqual(WaqarArabic.relativeTime(seconds: 59), "بعد أقل من دقيقة")
        XCTAssertEqual(WaqarArabic.relativeTime(seconds: 0), "بعد أقل من دقيقة")
        XCTAssertEqual(WaqarArabic.relativeTime(seconds: -30), "منذ أقل من دقيقة")
    }
    func testAyahCountAgreementForSurahIndex() {
        XCTAssertEqual(WaqarArabic.ayahs(7), "7 آيات", "al-Fatihah")
        XCTAssertEqual(WaqarArabic.ayahs(3), "3 آيات", "the shortest surahs")
        XCTAssertEqual(WaqarArabic.ayahs(110), "110 آيات", "al-Kahf: last two digits decide")
        XCTAssertEqual(WaqarArabic.ayahs(286), "286 آية", "al-Baqarah")
        XCTAssertEqual(WaqarArabic.ayahs(6236), "6236 آية")
        XCTAssertEqual(WaqarArabic.ayahs(1), "آية واحدة")
        XCTAssertEqual(WaqarArabic.ayahs(2), "آيتان")
    }
    func testArabicLocaleUsesArabicIndicDigitsForTimes() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Riyadh")!
        let date = calendar.date(from: DateComponents(year: 2026, month: 11, day: 10, hour: 12, minute: 10))!
        let formatter = DateFormatter()
        formatter.locale = WaqarArabic.locale
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "HH:mm"
        XCTAssertEqual(formatter.string(from: date), "12:10")
    }
    func testApprovedAppGroupIdentifier() {
        XCTAssertEqual(WaqarWidgetStorage.appGroup, "group.com.saudux.waqar")
    }
    func testFiveTabsAndLabels() {
        XCTAssertEqual(WaqarTab.allCases.map(\.arabicTitle), ["الرئيسية", "القرآن", "الأذكار", "القبلة", "المزيد"])
        XCTAssertEqual(Set(WaqarTab.allCases.map(\.id)).count, 5)
    }
    func testUnknownPrayerRemainsUnknown() {
        let s = WaqarWidgetSnapshot(savedAt: .now)
        XCTAssertFalse(s.hasValidFuturePrayer(relativeTo: .now))
        XCTAssertNil(s.quranPage)
        XCTAssertNil(s.city)
    }
    func testNeverRenderExpiredPrayer() {
        let now = Date()
        let s = WaqarWidgetSnapshot(savedAt: now, nextPrayerArabicName: "الظهر", nextPrayerDate: now.addingTimeInterval(-60))
        XCTAssertFalse(s.hasValidFuturePrayer(relativeTo: now))
    }
    func testAcceptFuturePrayer() {
        let now = Date()
        let s = WaqarWidgetSnapshot(savedAt: now, nextPrayerArabicName: "العصر", nextPrayerDate: now.addingTimeInterval(600))
        XCTAssertTrue(s.hasValidFuturePrayer(relativeTo: now))
    }
    func testKhatmaProgressClamped() {
        XCTAssertEqual(WaqarWidgetSnapshot(savedAt: .now, khatmaPagesConfirmed: 605).khatmaPagesConfirmed, 604)
        XCTAssertEqual(WaqarWidgetSnapshot(savedAt: .now, khatmaPagesConfirmed: -1).khatmaPagesConfirmed, 0)
    }
    func testQuranPageNotInvented() {
        XCTAssertNil(WaqarWidgetSnapshot(savedAt: .now, quranPage: 605).quranPage)
        XCTAssertEqual(WaqarWidgetSnapshot(savedAt: .now, quranPage: 604).quranPage, 604)
    }
    func testSerializationRoundtrip() throws {
        let s = WaqarWidgetSnapshot(savedAt: Date(timeIntervalSince1970: 123), city: "الرياض", quranPage: 3, khatmaPagesConfirmed: 4)
        let encoded = try JSONEncoder().encode(s)
        XCTAssertEqual(try JSONDecoder().decode(WaqarWidgetSnapshot.self, from: encoded), s)
    }
    func testStorageWithIsolatedDefaults() {
        let suiteName = "test.waqar.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let s = WaqarWidgetSnapshot(savedAt: .now, city: "الرياض")
        XCTAssertTrue(WaqarWidgetStorage.save(s, to: defaults))
        XCTAssertEqual(WaqarWidgetStorage.load(from: defaults), s)
        XCTAssertFalse(WaqarWidgetStorage.save(s, to: nil))
    }
    func testDhikrCountsNeverNegative() {
        let s = WaqarWidgetSnapshot(savedAt: .now, morningDhikrCompleted: -2, eveningDhikrCompleted: -3)
        XCTAssertEqual(s.morningDhikrCompleted, 0)
        XCTAssertEqual(s.eveningDhikrCompleted, 0)
    }

    /// D275: a surah's name in a widget's own face has no mark that the face would set apart.
    func testASurahsNameInPlainLetters() {
        for (marked, plain) in [("الشَّرۡحِ 5", "الشرح 5"), ("آلِ عِمۡرَانَ", "آل عمران"), ("البَقَرَةِ", "البقرة"), ("ٱلرَّحۡمَٰنِ", "الرحمن"),
                                ("سَبَإٖ", "سبأ"), ("النَّبَإِ 2", "النبأ 2"), ("الكهف", "الكهف"), ("Al-Kahf", "Al-Kahf")] {
            XCTAssertEqual(WaqarPlainName.of(marked), plain)
        }
    }
}
