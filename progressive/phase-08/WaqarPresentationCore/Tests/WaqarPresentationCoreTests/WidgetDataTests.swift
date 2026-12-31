import XCTest
@testable import WaqarPresentationCore

/// Phase 07: deep links, the shared widget snapshot (backward compatible), timeline logic and
/// formatting. Prayer times here are SYNTHETIC fixtures, never a timetable.
final class WidgetDataTests: XCTestCase {
    private let riyadh = TimeZone(identifier: "Asia/Riyadh")!
    private func date(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

    private func day(_ key: String, _ times: [String], sunrise: String) -> WaqarWidgetPrayerDay {
        let names = ["الفجر", "الظهر", "العصر", "المغرب", "العشاء"]
        return WaqarWidgetPrayerDay(localDay: key,
                                    prayers: zip(names, times).map { WaqarPrayerWidgetTime(name: $0.0, time: date($0.1)) },
                                    sunrise: date(sunrise))
    }

    /// Riyadh (UTC+3): 26 Oct 2026 and 27 Oct 2026.
    private var snapshot: WaqarWidgetSnapshot {
        WaqarWidgetSnapshot(savedAt: date("2026-10-26T00:00:00Z"), city: "الرياض",
                            khatmaPagesConfirmed: 10, timeZoneIdentifier: "Asia/Riyadh",
                            days: [day("2026-10-26", ["2026-10-26T01:45:00Z", "2026-10-26T08:40:00Z", "2026-10-26T11:55:00Z",
                                                      "2026-10-26T14:25:00Z", "2026-10-26T15:55:00Z"], sunrise: "2026-10-26T03:00:00Z"),
                                   day("2026-10-27", ["2026-10-27T01:46:00Z", "2026-10-27T08:40:00Z", "2026-10-27T11:54:00Z",
                                                      "2026-10-27T14:24:00Z", "2026-10-27T15:54:00Z"], sunrise: "2026-10-27T03:01:00Z")],
                            performedLocalDay: "2026-10-26", performedPrayerNames: ["الفجر", "الظهر"],
                            quranSurahName: "البقرة", quranAyah: 5, adhkarReleased: false)
    }

    // MARK: Deep links

    func testDeepLinkRoutes() {
        let parse = { (s: String) in WaqarDeepLink.parse(URL(string: s)!) }
        XCTAssertEqual(parse("waqar://quran/page/50"), .quranPage(50))
        XCTAssertEqual(parse("waqar://quran/page/1"), .quranPage(1))
        XCTAssertEqual(parse("waqar://quran/page/604"), .quranPage(604))
        XCTAssertEqual(parse("waqar://quran/resume"), .quranResume)
        XCTAssertEqual(parse("waqar://qibla"), .qibla)
        XCTAssertEqual(parse("waqar://qibla")?.tab, .qibla)
        XCTAssertEqual(parse("waqar://prayer"), .tab(.home), "legacy prayer links remain compatible")
        XCTAssertEqual(parse("waqar://prayer/times"), .prayerTimes)
        XCTAssertEqual(parse("waqar://prayer/times")?.tab, .more)
        XCTAssertEqual(parse("waqar://dua/2026-11-06"), .dailyDua(day: "2026-11-06"))
        XCTAssertEqual(parse("waqar://dua/2026-11-06")?.tab, .home)
        XCTAssertEqual(parse("WAQAR://Quran"), .tab(.quran), "scheme and host are case-insensitive")
        XCTAssertEqual(parse("waqar://more"), .tab(.more))
        for link in [WaqarDeepLink.quranPage(77), .tasbih, .quranResume, .qibla, .tab(.adhkar), .tab(.home),
                     .prayerTimes, .dailyDua(day: "2026-11-06"), .nameOfDay, .hadithOfDay] {
            XCTAssertEqual(WaqarDeepLink.parse(link.url), link, "round trip \(link)")
        }
    }

    /// D230: a shared dhikr's link opens that dhikr; any other web address is not the app's.
    func testDhikrWebLinks() {
        let parse = { (s: String) in WaqarDeepLink.parse(URL(string: s)!) }
        XCTAssertEqual(parse("https://waqarapp.com/d/MORNING_H98"), .dhikr(id: "MORNING_H98"))
        XCTAssertEqual(parse("https://www.waqarapp.com/d/AFTER_PRAYER_H69_4"), .dhikr(id: "AFTER_PRAYER_H69_4"))
        XCTAssertEqual(parse("https://WAQARAPP.com/d/EVENING_H86"), .dhikr(id: "EVENING_H86"), "the host is case-insensitive")
        XCTAssertEqual(parse("https://waqarapp.com/d/MORNING_H98")?.tab, .adhkar)
        XCTAssertEqual(WaqarDeepLink.dhikr(id: "SLEEP_H104").url.absoluteString, "https://waqarapp.com/d/SLEEP_H104")
        XCTAssertEqual(WaqarDeepLink.parse(WaqarDeepLink.dhikr(id: "MORNING_H91").url), .dhikr(id: "MORNING_H91"), "round trip")
        for other in ["https://waqarapp.com/", "https://waqarapp.com/#morning", "https://waqarapp.com/d/",
                      "https://waqarapp.com/d/morning_h98", "https://waqarapp.com/d/1MORNING", "https://waqarapp.com/d/MORNING-H98",
                      "https://waqarapp.com/d/MORNING_H98/more", "https://waqarapp.com/x/MORNING_H98",
                      "https://evil.com/d/MORNING_H98", "https://waqarapp.com.evil.com/d/MORNING_H98",
                      "https://user@waqarapp.com/d/MORNING_H98", "https://waqarapp.com:8443/d/MORNING_H98",
                      "http://waqarapp.com/d/MORNING_H98", "https://waqarapp.com/d/" + String(repeating: "A", count: 49)] {
            XCTAssertNil(parse(other), other)
        }
        XCTAssertEqual(parse("waqar://adhkar/morning"), .adhkarSection(.morning), "waqar:// links are unchanged")
    }

    func testMalformedAndHostileLinksNeverGuessAPage() {
        let parse = { (s: String) in WaqarDeepLink.parse(URL(string: s)!) }
        for bad in ["waqar://quran/page/0", "waqar://quran/page/605", "waqar://quran/page/-1", "waqar://quran/page/abc",
                    "waqar://quran/page/012", "waqar://quran/page/1e3", "waqar://quran/page/50/extra",
                    "waqar://quran/page/%D9%A5%D9%A0", "waqar://quran/page/99999999999999999999", "waqar://quran/../../etc"] {
            XCTAssertEqual(parse(bad), .tab(.quran), bad)
        }
        for bad in ["waqar://dua/not-a-date", "waqar://dua/2026-00-06",
                    "waqar://dua/2026-11-00", "waqar://dua/2026-11-06/other"] {
            XCTAssertEqual(parse(bad), .tab(.home), bad)
        }
        XCTAssertEqual(parse("waqar://user:pass@quran/page/5"), .tab(.home), "credentials are rejected")
        XCTAssertEqual(parse("waqar://quran:8080/page/5"), .tab(.home), "ports are rejected")
        XCTAssertEqual(parse("waqar://" + String(repeating: "a", count: 400)), .tab(.home), "oversized input")
        XCTAssertEqual(parse("waqar://evil.example.com/quran/page/5"), .tab(.home))
        XCTAssertNil(parse("https://waqar/quran/page/5"), "foreign schemes are ignored")
        XCTAssertNil(parse("javascript:alert(1)"))
    }

    // MARK: Snapshot compatibility

    func testSnapshotWrittenBeforePhase07StillDecodes() throws {
        let v1 = #"{"savedAt":0,"city":"الرياض","nextPrayerArabicName":"العصر","nextPrayerDate":100,"prayerTimes":[],"quranPage":12,"khatmaPagesConfirmed":3,"morningDhikrCompleted":0,"eveningDhikrCompleted":0}"#
        let decoded = try JSONDecoder().decode(WaqarWidgetSnapshot.self, from: Data(v1.utf8))
        XCTAssertEqual(decoded.quranPage, 12)
        XCTAssertEqual(decoded.khatmaPagesConfirmed, 3)
        XCTAssertNil(decoded.schemaVersion)
        XCTAssertNil(decoded.days)
        XCTAssertNil(decoded.timeZoneIdentifier)
        XCTAssertNil(decoded.adhkarReleased)
        // Legacy next prayer still works; without a zone no clock time is shown (no device-zone guess).
        XCTAssertEqual(WaqarWidgetTimeline.nextPrayer(in: decoded, at: Date(timeIntervalSinceReferenceDate: 50))?.name, "العصر")
        XCTAssertNil(WaqarWidgetTimeline.today(in: decoded, at: Date(timeIntervalSinceReferenceDate: 50)))
    }

    func testSnapshotRoundTripsThroughTheSharedStore() throws {
        let suite = "waqar.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertTrue(WaqarWidgetStorage.save(snapshot, to: defaults))
        let loaded = try XCTUnwrap(WaqarWidgetStorage.load(from: defaults))
        XCTAssertEqual(loaded, snapshot)
        XCTAssertEqual(loaded.schemaVersion, WaqarWidgetSnapshot.currentSchemaVersion)
        XCTAssertEqual(WaqarWidgetStorage.snapshotKey, "waqar.widget.snapshot.v1", "same key: existing data is kept")
        XCTAssertNil(WaqarWidgetStorage.load(from: nil))
    }

    func testSnapshotSanitisesValues() {
        let s = WaqarWidgetSnapshot(savedAt: Date(), quranPage: 700, khatmaPagesConfirmed: 900,
                                    timeZoneIdentifier: "Mars/Olympus", quranSurahName: "  ", quranAyah: 0)
        XCTAssertNil(s.quranPage)
        XCTAssertEqual(s.khatmaPagesConfirmed, 604)
        XCTAssertNil(s.timeZoneIdentifier, "an unknown zone is dropped, never guessed")
        XCTAssertNil(s.quranSurahName)
        XCTAssertNil(s.quranAyah)
        XCTAssertNil(s.quranAyahText)
        XCTAssertNil(WaqarWidgetSnapshot(savedAt: Date(), quranAyahText: " \n").quranAyahText, "blank text is dropped")
        XCTAssertEqual(WaqarWidgetSnapshot(savedAt: Date(), quranAyahText: "الٓمٓ ۝١").quranAyahText, "الٓمٓ ۝١")
    }

    /// D159: a snapshot written before the ayah text existed still decodes, with no text.
    func testOldSnapshotWithoutAyahTextDecodes() throws {
        var old = snapshot
        old.quranAyahText = nil
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(old)) as! [String: Any]
        json.removeValue(forKey: "quranAyahText")
        let decoded = try JSONDecoder().decode(WaqarWidgetSnapshot.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertNil(decoded.quranAyahText)
        XCTAssertEqual(decoded.quranAyah, 5)
    }

    // MARK: Timeline

    func testNextPrayerAdvancesOnItsOwnAndStopsWhenTheScheduleRunsOut() {
        let s = snapshot
        XCTAssertEqual(WaqarWidgetTimeline.nextPrayer(in: s, at: date("2026-10-26T09:00:00Z"))?.name, "العصر")
        XCTAssertEqual(WaqarWidgetTimeline.nextPrayer(in: s, at: date("2026-10-26T11:55:00Z"))?.name, "المغرب", "strictly after")
        let afterIsha = WaqarWidgetTimeline.nextPrayer(in: s, at: date("2026-10-26T20:00:00Z"))
        XCTAssertEqual(afterIsha?.name, "الفجر")
        XCTAssertEqual(afterIsha?.time, date("2026-10-27T01:46:00Z"), "tomorrow's Fajr")
        XCTAssertNil(WaqarWidgetTimeline.nextPrayer(in: s, at: date("2026-10-28T00:00:00Z")), "stale: nothing invented")
    }

    func testTodayFollowsThePrayerLocationsMidnightNotTheDevices() {
        let s = snapshot
        // 21:30 UTC on the 26th is 00:30 on the 27th in Riyadh.
        XCTAssertEqual(WaqarWidgetTimeline.today(in: s, at: date("2026-10-26T21:30:00Z"))?.localDay, "2026-10-27")
        XCTAssertEqual(WaqarWidgetTimeline.today(in: s, at: date("2026-10-26T20:59:00Z"))?.localDay, "2026-10-26")
        XCTAssertNil(WaqarWidgetTimeline.today(in: s, at: date("2026-10-28T09:00:00Z")))
    }

    func testPerformedPrayersCountOnlyOnTheirOwnDay() {
        let s = snapshot
        XCTAssertEqual(WaqarWidgetTimeline.performedToday(in: s, at: date("2026-10-26T10:00:00Z")), ["الفجر", "الظهر"])
        XCTAssertNil(WaqarWidgetTimeline.performedToday(in: s, at: date("2026-10-26T21:30:00Z")), "after local midnight")
    }

    func testEntryDatesChangeAtEachPrayerBeforeEachPrayerAndAtMidnight() {
        let now = date("2026-10-26T09:00:00Z")
        let dates = WaqarWidgetTimeline.entryDates(for: snapshot, now: now)
        XCTAssertEqual(dates.first, now)
        XCTAssertEqual(dates, dates.sorted())
        XCTAssertEqual(Set(dates).count, dates.count)
        XCTAssertTrue(dates.contains(date("2026-10-26T11:55:00Z")), "Asr")
        XCTAssertTrue(dates.contains(date("2026-10-26T11:25:00Z")), "30 minutes before Asr")
        XCTAssertTrue(dates.contains(date("2026-10-26T21:00:00Z")), "Riyadh midnight")
        XCTAssertFalse(dates.contains(date("2026-10-26T08:40:00Z")), "past prayers are not entries")
        XCTAssertLessThanOrEqual(dates.count, WaqarWidgetTimeline.maximumEntries)
        XCTAssertEqual(WaqarWidgetTimeline.entryDates(for: nil, now: now), [now])
        let refresh = WaqarWidgetTimeline.refreshDate(for: dates, now: now)
        XCTAssertGreaterThan(refresh, now)
        XCTAssertLessThanOrEqual(refresh, now.addingTimeInterval(6 * 3600))
    }

    func testRelevanceRisesBeforeAPrayer() {
        XCTAssertGreaterThan(WaqarWidgetTimeline.relevance(for: snapshot, at: date("2026-10-26T11:40:00Z")),
                             WaqarWidgetTimeline.relevance(for: snapshot, at: date("2026-10-26T09:00:00Z")))
        XCTAssertEqual(WaqarWidgetTimeline.relevance(for: nil, at: Date()), 0)
    }

    func testTimesAreFormattedInTheLocationsZone() {
        let instant = date("2026-10-26T11:55:00Z")
        let riyadhTime = WaqarArabic.time(instant, timeZone: riyadh)
        let tokyoTime = WaqarArabic.time(instant, timeZone: TimeZone(identifier: "Asia/Tokyo")!)
        // 11:55 UTC is 2:55 pm in Riyadh and 8:55 pm in Tokyo (separators may carry direction marks).
        // D46: Western digits are used everywhere (ar_SA@numbers=latn).
        XCTAssertTrue(riyadhTime.contains("2") && riyadhTime.contains("55") && !riyadhTime.contains("8"), riyadhTime)
        XCTAssertTrue(tokyoTime.contains("8") && tokyoTime.contains("55") && !tokyoTime.contains("2"), tokyoTime)
        XCTAssertFalse(riyadhTime.unicodeScalars.contains { (0x0660...0x0669).contains($0.value) }, "no Arabic-Indic digits")
    }

    func testGallerySampleIsMarkedAndNeverClaimsReleasedAdhkar() {
        let sample = WaqarWidgetTimeline.sampleSnapshot(now: date("2026-10-26T09:00:00Z"))
        XCTAssertEqual(sample.city, "مثال")
        XCTAssertEqual(sample.adhkarReleased, false)
        XCTAssertNotNil(WaqarWidgetTimeline.nextPrayer(in: sample, at: date("2026-10-26T09:00:00Z")))
    }

    // MARK: «دعاء اليوم», «آية اليوم» and the prayer ring (2026-11-03)

    func testDailyTextFollowsTheLocationsDayAndIsAbsentWhenNotWritten() {
        var s = snapshot
        s.dailyTexts = [WaqarWidgetDailyText(localDay: "2026-10-26", dua: "أ", duaReference: "1", duaIsQuran: true,
                                             verse: "ب", verseReference: "2"),
                        WaqarWidgetDailyText(localDay: "2026-10-27", dua: "ج", duaReference: "3", duaIsQuran: false,
                                             verse: nil, verseReference: nil)]
        // 21:30 UTC on the 26th is already the 27th in Riyadh.
        XCTAssertEqual(WaqarWidgetTimeline.dailyText(in: s, at: date("2026-10-26T20:00:00Z"))?.dua, "أ")
        XCTAssertEqual(WaqarWidgetTimeline.dailyText(in: s, at: date("2026-10-26T21:30:00Z"))?.dua, "ج")
        XCTAssertNil(WaqarWidgetTimeline.dailyText(in: s, at: date("2026-10-28T12:00:00Z")))
        XCTAssertNil(WaqarWidgetTimeline.dailyText(in: snapshot, at: date("2026-10-26T12:00:00Z")))
    }

    func testEmptyDailyTextsAreDroppedAndHijriOffsetIsClamped() {
        let text = WaqarWidgetDailyText(localDay: "2026-10-26", dua: "  ", duaReference: nil, duaIsQuran: false,
                                        verse: "", verseReference: nil)
        XCTAssertNil(text.dua)
        XCTAssertNil(text.verse)
        XCTAssertEqual(WaqarWidgetSnapshot(savedAt: .now, hijriDayOffset: 5).hijriDayOffset, 2)
        XCTAssertEqual(WaqarWidgetSnapshot(savedAt: .now, hijriDayOffset: -9).hijriDayOffset, -2)
        XCTAssertNil(WaqarWidgetSnapshot(savedAt: .now).hijriDayOffset)
    }

    func testPreviousPrayerIsTheLastTimeAlreadyPassed() {
        XCTAssertEqual(WaqarWidgetTimeline.previousPrayer(in: snapshot, at: date("2026-10-26T10:00:00Z"))?.name, "الظهر")
        XCTAssertEqual(WaqarWidgetTimeline.previousPrayer(in: snapshot, at: date("2026-10-26T23:00:00Z"))?.name, "العشاء")
        XCTAssertNil(WaqarWidgetTimeline.previousPrayer(in: snapshot, at: date("2026-10-25T23:00:00Z")))
    }
    // MARK: Additional independent prayer widget #17 (2026-11-06)

    func testApprovedPrayerWidgetTransitionsAndThirtyMinuteCutoff() {
        var s = snapshot
        s.performedPrayerNames = ["الفجر"]
        let before = date("2026-10-26T08:39:00Z")
        let entered = date("2026-10-26T08:45:00Z")
        let finished = date("2026-10-26T09:11:00Z")

        guard case .upcoming(let next) = WaqarApprovedPrayerPolicy.state(in: s, at: before) else {
            return XCTFail("before adhan must show the next prayer")
        }
        XCTAssertEqual(next.name, "الظهر")
        guard case .entered(let current, let following) = WaqarApprovedPrayerPolicy.state(in: s, at: entered) else {
            return XCTFail("first 30 minutes require deliberate confirmation")
        }
        XCTAssertEqual(current.name, "الظهر")
        XCTAssertEqual(following?.name, "العصر")
        guard case .upcoming(let after) = WaqarApprovedPrayerPolicy.state(in: s, at: finished) else {
            return XCTFail("after 30 minutes show the true upcoming prayer without marking Dhuhr")
        }
        XCTAssertEqual(after.name, "العصر")
        XCTAssertEqual(s.performedPrayerNames, ["الفجر"])
        XCTAssertEqual(WaqarApprovedPrayerPolicy.state(in: nil, at: entered), .unavailable)

        s.performedPrayerNames = ["الفجر", "الظهر"]
        guard case .confirmed(let confirmed, let following) = WaqarApprovedPrayerPolicy.state(in: s, at: entered) else {
            return XCTFail("confirmed prayer gets ✓ and upcoming next prayer")
        }
        XCTAssertEqual(confirmed.name, "الظهر")
        XCTAssertEqual(following?.name, "العصر")
        // After the approved 30-minute period, even a confirmed prayer must
        // yield to the upcoming prayer rather than sticking to its ✓ state.
        guard case .upcoming(let afterConfirmationWindow) =
            WaqarApprovedPrayerPolicy.state(in: s, at: finished) else {
            return XCTFail("confirmation does not extend the 30-minute current-prayer window")
        }
        XCTAssertEqual(afterConfirmationWindow.name, "العصر")
    }

    func testApprovedPrayerWidgetThirtyMinuteBoundaryKeepsNextPrayerVisible() {
        var s = snapshot
        s.performedPrayerNames = ["الفجر"]
        let atDhuhrAdhan = date("2026-10-26T08:40:00Z")
        let justBeforeCutoff = date("2026-10-26T09:09:59Z")
        let atCutoff = date("2026-10-26T09:10:00Z")

        // The button is available at adhan and until (but not including) minute 30.
        for instant in [atDhuhrAdhan, justBeforeCutoff] {
            guard case .entered(let prayer, _) = WaqarApprovedPrayerPolicy.state(in: s, at: instant) else {
                return XCTFail("Dhuhr must remain confirmable during its 30-minute window")
            }
            XCTAssertEqual(prayer.name, "الظهر")
        }
        guard case .upcoming(let afterCutoff) = WaqarApprovedPrayerPolicy.state(in: s, at: atCutoff) else {
            return XCTFail("the 30-minute cutoff must restore the next prayer")
        }
        XCTAssertEqual(afterCutoff.name, "العصر")
        XCTAssertEqual(s.performedPrayerNames, ["الفجر"], "a timeout never marks a prayer as performed")

        s.performedPrayerNames = ["الفجر", "الظهر"]
        guard case .confirmed(let prayer, _) = WaqarApprovedPrayerPolicy.state(in: s, at: justBeforeCutoff) else {
            return XCTFail("a real confirmation shows only inside the same window")
        }
        XCTAssertEqual(prayer.name, "الظهر")
        guard case .upcoming(let afterConfirmedCutoff) = WaqarApprovedPrayerPolicy.state(in: s, at: atCutoff) else {
            return XCTFail("an earlier confirmation must not obscure the next prayer")
        }
        XCTAssertEqual(afterConfirmedCutoff.name, "العصر")
    }

    func testDirectWidgetPrayerConfirmationIsRealIdempotentAndDateScoped() throws {
        let suite = "waqar.prayer17.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var s = snapshot
        s.performedPrayerNames = ["الفجر"]
        XCTAssertTrue(WaqarWidgetStorage.save(s, to: defaults))
        let pressed = date("2026-10-26T08:45:00Z")

        XCTAssertFalse(WaqarWidgetPrayerActions.confirm(prayerName: "الظهر", localDay: "2026-10-25",
                                                        now: pressed, defaults: defaults))
        XCTAssertFalse(WaqarWidgetPrayerActions.confirm(prayerName: "الظهر", localDay: "2026-10-26",
                                                        now: date("2026-10-26T08:39:00Z"), defaults: defaults))
        XCTAssertFalse(WaqarWidgetPrayerActions.confirm(prayerName: "الظهر", localDay: "2026-10-26",
                                                        now: date("2026-10-26T09:11:00Z"), defaults: defaults))
        XCTAssertFalse(WaqarWidgetPrayerActions.confirm(prayerName: "invalid", localDay: "2026-10-26",
                                                        now: pressed, defaults: defaults))
        XCTAssertEqual(WaqarWidgetPrayerActions.pending(from: defaults).count, 0)
        XCTAssertTrue(WaqarWidgetPrayerActions.confirm(prayerName: "الظهر", localDay: "2026-10-26",
                                                       now: pressed, defaults: defaults))
        XCTAssertTrue(WaqarWidgetPrayerActions.confirm(prayerName: "الظهر", localDay: "2026-10-26",
                                                       now: pressed, defaults: defaults), "second tap is idempotent")
        XCTAssertEqual(WaqarWidgetPrayerActions.pending(from: defaults).count, 1)
        XCTAssertTrue(try XCTUnwrap(WaqarWidgetStorage.load(from: defaults)).performedPrayerNames?.contains("الظهر") == true)

        let receipts = WaqarWidgetPrayerActions.pending(from: defaults)
        WaqarWidgetPrayerActions.acknowledge(receipts, from: defaults)
        XCTAssertTrue(WaqarWidgetPrayerActions.pending(from: defaults).isEmpty)
    }

    func testWidgetConfirmationDoesNotCarryPerformedNamesAcrossLocalMidnight() throws {
        let suite = "waqar.prayer17.midnight.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertTrue(WaqarWidgetStorage.save(snapshot, to: defaults))
        let secondDay = date("2026-10-27T01:50:00Z")
        XCTAssertTrue(WaqarWidgetPrayerActions.confirm(prayerName: "الفجر", localDay: "2026-10-27",
                                                       now: secondDay, defaults: defaults))
        let updated = try XCTUnwrap(WaqarWidgetStorage.load(from: defaults))
        XCTAssertEqual(updated.performedLocalDay, "2026-10-27")
        XCTAssertEqual(updated.performedPrayerNames ?? [], ["الفجر"],
                       "yesterday's Dhuhr must NOT be carried into today")
        WaqarWidgetPrayerActions.cancel(prayerName: "الفجر", localDay: "2026-10-27", from: defaults)
        XCTAssertTrue(WaqarWidgetPrayerActions.pending(from: defaults).isEmpty)
    }

}
