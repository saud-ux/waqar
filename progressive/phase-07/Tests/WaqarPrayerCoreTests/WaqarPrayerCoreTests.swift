import XCTest
import Foundation
@testable import WaqarPrayerCore

final class WaqarPrayerCoreTests: XCTestCase {
    let zone = TimeZone(identifier: "Asia/Riyadh")!
    func time(_ day: String = "2026-10-26", _ hour: Int, _ minute: Int = 0, tz: TimeZone? = nil) -> Date {
        let t = tz ?? zone
        let ds = day.split(separator:"-").compactMap { Int($0) }
        var cal = Calendar(identifier: .gregorian); cal.timeZone=t
        return cal.date(from: DateComponents(timeZone: t, year: ds[0], month: ds[1], day: ds[2], hour:hour, minute:minute))!
    }
    func time(_ hour: Int, _ minute: Int = 0) -> Date { time("2026-10-26", hour, minute) }
    func day(_ name: String="2026-10-26", city: String?="الرياض", tz: TimeZone?=nil) -> WaqarPrayerDay {
        let t = tz ?? zone
        return WaqarPrayerDay(localDay:name, timeZoneIdentifier:t.identifier, cityName:city, times:[
            .fajr:time(name,5,0,tz:t),.dhuhr:time(name,12,0,tz:t),
            .asr:time(name,15,15,tz:t),.maghrib:time(name,18,0,tz:t),.isha:time(name,19,30,tz:t)
        ], sunrise:time(name,6,20,tz:t))!
    }
    func plan(_ p: WaqarReminderPreferences, day d: WaqarPrayerDay?=nil, now:Date?=nil, authorized:Bool=true) -> [WaqarPlannedNotice] {
        WaqarNoticePlanner().plan(days:[d ?? day()], preferences:p, notificationsAuthorized:authorized,
                                  now: now ?? time("2026-10-25",0))
    }
    func coords(_ lat:Double, _ long:Double)->WaqarCoordinates { WaqarCoordinates(latitude: lat, longitude: long)! }
    func fix(_ lat:Double, _ long:Double,at:Date,zone:String?="Asia/Riyadh",accuracy:Double=25)->WaqarLocationFix {
        .init(coordinates:coords(lat,long),timestamp:at,accuracyMeters:accuracy,timeZoneIdentifier:zone)
    }

    func testInvalidCoordinates() { XCTAssertNil(WaqarCoordinates(latitude: 91, longitude: 0)); XCTAssertNil(WaqarCoordinates(latitude: 0, longitude: -Double.infinity)) }
    func testCoordinatesDistance() { XCTAssertLessThan(coords(24.7136,46.6753).distanceMeters(to:coords(24.715,46.68)),1000); XCTAssertGreaterThan(coords(24.7136,46.6753).distanceMeters(to:coords(21.4225,39.8262)),700_000) }
    func testDayRejectsMissingPrayer() { XCTAssertNil(WaqarPrayerDay(localDay:"2026-10-26",timeZoneIdentifier:zone.identifier,cityName:nil,times:[.fajr:time(5)])) }
    func testDayRejectsWrongOrdering() { let d=day(); var times=d.times; times[.maghrib]=time(11); XCTAssertNil(WaqarPrayerDay(localDay:d.localDay,timeZoneIdentifier:d.timeZoneIdentifier,cityName:nil,times:times)) }
    func testDayRejectsWrongDate() { let d=day(); XCTAssertNil(WaqarPrayerDay(localDay:"2026-10-27",timeZoneIdentifier:d.timeZoneIdentifier,cityName:nil,times:d.times)) }
    func testDayRejectsInvalidDate() { let d=day(); XCTAssertNil(WaqarPrayerDay(localDay:"2026-02-30",timeZoneIdentifier:d.timeZoneIdentifier,cityName:nil,times:d.times)) }
    func testDayRejectsInvalidTimeZone() { let d=day(); XCTAssertNil(WaqarPrayerDay(localDay:d.localDay,timeZoneIdentifier:"Mars/West",cityName:nil,times:d.times)) }
    func testFridayUsesLocalCalendar() { XCTAssertTrue(day("2026-10-30").isFriday); XCTAssertFalse(day("2026-10-26").isFriday) }
    func testNextIsEarliestAfterNow() { let n=WaqarPrayerTimeline.next(in:[day()],now:time(13)); XCTAssertEqual(n?.prayer,.asr); XCTAssertEqual(n?.time,time(15,15)) }
    func testCurrentNilBeforeFirstPrayer() { XCTAssertNil(WaqarPrayerTimeline.current(in:[day()],now:time(4,30))) }
    func testCurrentIsLatestAtOrBeforeNow() { let c=WaqarPrayerTimeline.current(in:[day()],now:time(16)); XCTAssertEqual(c?.prayer,.asr); XCTAssertEqual(c?.time,time(15,15)) }
    func testCurrentIncludesExactMoment() { XCTAssertEqual(WaqarPrayerTimeline.current(in:[day()],now:time(15,15))?.prayer,.asr) }
    func testCurrentAfterIshaStaysIsha() { let c=WaqarPrayerTimeline.current(in:[day(),day("2026-10-27")],now:time(23)); XCTAssertEqual(c?.prayer,.isha); XCTAssertEqual(c?.time,time(19,30)) }
    func testCurrentCrossesIntoNextDay() { let c=WaqarPrayerTimeline.current(in:[day(),day("2026-10-27")],now:time("2026-10-27",6)); XCTAssertEqual(c?.prayer,.fajr); XCTAssertEqual(c?.time,time("2026-10-27",5)) }
    func testNoOptInNoNotifications() { XCTAssertTrue(plan(.init()).isEmpty) }
    func testOSPermissionDeniedNoNotifications() { var p=WaqarReminderPreferences(); p.enabledKinds=[.adhan]; XCTAssertTrue(plan(p, authorized:false).isEmpty) }
    func testAdhanCopyCityAndCount() { var p=WaqarReminderPreferences(); p.enabledKinds=[.adhan]; let n=plan(p); XCTAssertEqual(n.count,5); XCTAssertEqual(n.first?.title,"حان وقت صلاة الفجر"); XCTAssertEqual(n.first?.body,"دخل وقت الصلاة في الرياض. تقبّل الله طاعتك.") }
    func testUnknownCityGraceful() { var p=WaqarReminderPreferences();p.enabledKinds=[.adhan];XCTAssertEqual(plan(p,day:day(city:nil)).first?.body,"دخل وقت صلاة الفجر. تقبّل الله طاعتك.") }
    func testIqamaManualOffsetOnly() { var p=WaqarReminderPreferences();p.enabledKinds=[.iqama];XCTAssertTrue(plan(p).isEmpty);p.iqamaOffsetsMinutes=[.fajr:20];let n=plan(p);XCTAssertEqual(n.count,1);XCTAssertEqual(n[0].title,"إقامة صلاة الفجر");XCTAssertEqual(n[0].body,"حان موعد الإقامة، الصلاة الصلاة.");XCTAssertEqual(n[0].date,time(5,20)) }
    func testIqamaRejectsBadOffset() { var p=WaqarReminderPreferences();p.enabledKinds=[.iqama];p.iqamaOffsetsMinutes=[.fajr:0,.dhuhr:200];XCTAssertTrue(plan(p).isEmpty) }
    func testBeforePrayerGrammarTen() { var p=WaqarReminderPreferences();p.enabledKinds=[.beforePrayer];let n=plan(p);XCTAssertEqual(n.first?.body,"تبقّى 10 دقائق على الأذان.");XCTAssertEqual(n.first?.date,time(4,50)) }
    func testBeforePrayerGrammarTwo() { var p=WaqarReminderPreferences();p.enabledKinds=[.beforePrayer];p.preAdhanMinutes=2;XCTAssertEqual(plan(p).first?.body,"تبقّى دقيقتان على الأذان.") }
    func testAfterPrayerDoesNotClaimCompleted() { var p=WaqarReminderPreferences();p.enabledKinds=[.afterPrayer];let n=plan(p);XCTAssertEqual(n.first?.body,"تذكير بأذكار ما بعد صلاة الفجر.");XCTAssertFalse(n.first!.body.contains("أديت")) }
    func testDailyAdhkarCountAndCopy() { var p=WaqarReminderPreferences();p.enabledKinds=[.morningAdhkar,.eveningAdhkar];let n=plan(p);XCTAssertEqual(n.count,2);XCTAssertEqual(n[0].date,time(5,15));XCTAssertEqual(n[1].date,time(15,30)) }
    func testQuranNoResumeFallback() { var p=WaqarReminderPreferences();p.enabledKinds=[.dailyQuran];p.dailyQuranHour=9;p.dailyQuranMinute=0;XCTAssertEqual(plan(p).first?.body,"حان وقت وردك اليومي من القرآن.") }
    func testQuranResumeApproved() { var p=WaqarReminderPreferences();p.enabledKinds=[.dailyQuran];p.dailyQuranHour=9;p.dailyQuranMinute=0;p.quranResume = .init(surah:"الكهف",page:293);XCTAssertEqual(plan(p).first?.body,"تابع القراءة من سورة الكهف، صفحة 293.") }
    func testQuranNoMadeUpHour() { var p=WaqarReminderPreferences();p.enabledKinds=[.dailyQuran];XCTAssertTrue(plan(p).isEmpty) }
    func testFridayOnlyOnFriday() { var p=WaqarReminderPreferences();p.enabledKinds=[.friday];p.fridayHour=10;p.fridayMinute=30;XCTAssertTrue(plan(p,day:day()).isEmpty);XCTAssertEqual(plan(p,day:day("2026-10-30")).count,1) }
    func testFridayDhuhrIsCalledJumuah() {
        var p=WaqarReminderPreferences();p.enabledKinds=[.adhan,.beforePrayer,.afterPrayer]
        let friday=plan(p,day:day("2026-10-30")).filter{$0.prayer == .dhuhr}
        XCTAssertEqual(friday.map(\.title).sorted(),["أذكار بعد الصلاة","اقترب وقت صلاة الجمعة","حان وقت صلاة الجمعة"].sorted())
        XCTAssertTrue(friday.contains{$0.body=="تذكير بأذكار ما بعد صلاة الجمعة."})
        XCTAssertTrue(plan(p,day:day()).contains{$0.title=="حان وقت صلاة الظهر"})
        XCTAssertTrue(plan(p,day:day("2026-10-30")).contains{$0.title=="حان وقت صلاة العصر"})
    }
    func testIftarRequiresExplicitVerifiedDate() { var p=WaqarReminderPreferences();p.enabledKinds=[.iftar];XCTAssertTrue(plan(p).isEmpty);p.iftarEligibleLocalDays=["2026-10-26"];let n=plan(p);XCTAssertEqual(n.count,1);XCTAssertEqual(n[0].date,time(18));XCTAssertTrue(n[0].body.contains("الرياض")) }
    func testLastThirdMustHaveNextDayFajr() { var p=WaqarReminderPreferences();p.enabledKinds=[.lastThird];XCTAssertTrue(plan(p).isEmpty);let n=WaqarNoticePlanner().plan(days:[day(),day("2026-10-27")],preferences:p,notificationsAuthorized:true,now:time("2026-10-25",0));XCTAssertEqual(n.count,1);XCTAssertEqual(n[0].date,time( "2026-10-27", 1,20)) }
    func testNoPastEvents() { var p=WaqarReminderPreferences();p.enabledKinds=[.adhan];XCTAssertEqual(plan(p,now:time(17)).count,2) }
    func testIDsDeterministicAndUnique() { var p=WaqarReminderPreferences();p.enabledKinds=Set(WaqarNoticeKind.allCases);p.iqamaOffsetsMinutes=[.fajr:15];p.dailyQuranHour=9;p.fridayHour=11;p.iftarEligibleLocalDays=["2026-10-26"];let n=plan(p);XCTAssertEqual(n.count,Set(n.map(\.id)).count);XCTAssertEqual(n,plan(p));XCTAssertTrue(n.allSatisfy{$0.id.hasPrefix(WaqarNoticePlanner.ownedPrefix)}) }
    func testLimitToFortyEightEarliest() { var p=WaqarReminderPreferences();p.enabledKinds=Set(WaqarNoticeKind.allCases);p.iqamaOffsetsMinutes=Dictionary(uniqueKeysWithValues:WaqarPrayer.allCases.map{($0,15)});p.dailyQuranHour=9;p.fridayHour=10;p.iftarEligibleLocalDays=Set(["2026-10-26","2026-10-27","2026-10-28"]);let n=WaqarNoticePlanner().plan(days:[day(),day("2026-10-27"),day("2026-10-28")],preferences:p,notificationsAuthorized:true,now:time("2026-10-25",0));XCTAssertEqual(n.count,48);XCTAssertEqual(n,n.sorted{ $0.date == $1.date ? $0.id < $1.id : $0.date < $1.date }) }
    func testLocationWhenInUseForeground() { let now=time(12);let old=fix(24.7136,46.6753,at:now.addingTimeInterval(-600));let new=fix(21.4225,39.8262,at:now);XCTAssertEqual(WaqarLocationPolicy().decide(authorization:.whenInUse,event:.openedApp,manualCitySelected:false,previous:old,candidate:new,now:now),.acceptAndRecalculate) }
    func testLocationWhenInUseNoBackground() { let now=time(12);XCTAssertEqual(WaqarLocationPolicy().decide(authorization:.whenInUse,event:.significantChangeBackground,manualCitySelected:false,previous:nil,candidate:fix(24,46,at:now),now:now),.ignoreBackgroundNotAllowed) }
    func testLocationAlwaysBackground() { let now=time(12);XCTAssertEqual(WaqarLocationPolicy().decide(authorization:.always,event:.significantChangeBackground,manualCitySelected:false,previous:nil,candidate:fix(24,46,at:now),now:now),.acceptAndRecalculate) }
    func testLocationDenied() { let now=time(12);XCTAssertEqual(WaqarLocationPolicy().decide(authorization:.denied,event:.openedApp,manualCitySelected:false,previous:nil,candidate:fix(24,46,at:now),now:now),.ignoreNoPermission) }
    func testLocationManualModeWins() { let now=time(12);XCTAssertEqual(WaqarLocationPolicy().decide(authorization:.always,event:.openedApp,manualCitySelected:true,previous:nil,candidate:fix(24,46,at:now),now:now),.ignoreManualMode) }
    func testLocationExplicitManualSelection() { let now=time(12);XCTAssertEqual(WaqarLocationPolicy().decide(authorization:.denied,event:.manualSelection,manualCitySelected:true,previous:nil,candidate:fix(24,46,at:now),now:now),.acceptAndRecalculate) }
    func testLocationSmallChange() { let now=time(12);XCTAssertEqual(WaqarLocationPolicy().decide(authorization:.always,event:.openedApp,manualCitySelected:false,previous:fix(24.7136,46.6753,at:now),candidate:fix(24.72,46.68,at:now),now:now),.ignoreSmallChange) }
    func testLocationStale() { let now=time(12);XCTAssertEqual(WaqarLocationPolicy().decide(authorization:.always,event:.openedApp,manualCitySelected:false,previous:nil,candidate:fix(24,46,at:now.addingTimeInterval(-7200)),now:now),.ignoreStaleOrInaccurate) }
    func testLocationInaccurate() { let now=time(12);XCTAssertEqual(WaqarLocationPolicy().decide(authorization:.always,event:.openedApp,manualCitySelected:false,previous:nil,candidate:fix(24,46,at:now,accuracy:9999),now:now),.ignoreStaleOrInaccurate) }
    func testLocationTimeZoneChangedEvenSmallDistance() { let now=time(12);XCTAssertEqual(WaqarLocationPolicy().decide(authorization:.always,event:.openedApp,manualCitySelected:false,previous:fix(24,46,at:now,zone:"Asia/Riyadh"),candidate:fix(24.001,46,at:now,zone:"Asia/Dubai"),now:now),.acceptAndRecalculate) }
}
