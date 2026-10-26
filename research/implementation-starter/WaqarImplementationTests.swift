import Foundation

@main struct WaqarImplementationTests {
    static func main() throws {
        guard CommandLine.arguments.count == 2 else {
            fatalError("Expected pack root containing config/WAQAR_NOTIFICATION_COPY_AR.json")
        }
        let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        let data = try Data(contentsOf: root.appendingPathComponent("config/WAQAR_NOTIFICATION_COPY_AR.json"))
        let renderer = try WaqarNotificationRenderer(catalogData: data)
        precondition(renderer.catalog.notifications.count == 10)
        let iqama = try renderer.render(id: "iqama", fields: ["prayer_name":"المغرب"])
        precondition(iqama.title == "إقامة صلاة المغرب")
        precondition(iqama.body == "حان موعد الإقامة، الصلاة الصلاة.")
        let adhan = try renderer.render(id: "adhan", fields: ["prayer_name":"الفجر", "city_name":"الرياض"])
        precondition(adhan.body == "دخل وقت الصلاة في الرياض. تقبّل الله طاعتك.")
        let unknownCity = try renderer.render(id: "iftar", fields: [:])
        precondition(unknownCity.body == "دخل وقت المغرب. تقبّل الله صيامك.")
        let quranNoHistory = try renderer.render(id: "daily_quran", fields: [:])
        precondition(quranNoHistory.body == "حان وقت وردك اليومي من القرآن.")
        let quranHistory = try renderer.render(id: "daily_quran", fields: ["surah_name":"الكهف", "page_num":"٢٩٣"])
        precondition(quranHistory.body == "تابع القراءة من سورة الكهف، صفحة ٢٩٣.")
        let before = try renderer.render(id: "before_prayer", fields: ["prayer_name":"العصر", "time_remaining":"10 دقائق"])
        precondition(before.body == "تبقّى 10 دقائق على الأذان.")

        let tz = TimeZone(identifier: "Asia/Riyadh")!
        let epoch = Date(timeIntervalSince1970: 0)
        precondition(WaqarDayKey.make(epoch, timeZone: tz) == "1970-01-01")
        var dhikr = WaqarAdhkarProgress()
        dhikr.increment(adhkarId: "morning01", period: .morning, day: "2026-10-26", targetRepetitions: 3)
        dhikr.increment(adhkarId: "morning01", period: .morning, day: "2026-10-26", targetRepetitions: 3)
        dhikr.increment(adhkarId: "morning01", period: .morning, day: "2026-10-26", targetRepetitions: 3)
        dhikr.increment(adhkarId: "morning01", period: .morning, day: "2026-10-26", targetRepetitions: 3)
        precondition(dhikr.value(for:"morning01",period:.morning,day:"2026-10-26") == 3)
        precondition(dhikr.value(for:"morning01",period:.morning,day:"2026-10-27") == 0)
        precondition(dhikr.value(for:"morning01",period:.morning,day:"2026-10-26") == 3) // history retained
        var khatma = WaqarKhatmaProgress()
        precondition(khatma.count == 0) // browsing alone NEVER increments
        precondition(khatma.confirmUserFinished(page: 7))
        precondition(!khatma.confirmUserFinished(page: 7))
        precondition(!khatma.confirmUserFinished(page: 605))
        precondition(khatma.count == 1)
        var prayerLog = WaqarPrayerPerformedLog()
        prayerLog.setPerformed(true, prayer:"asr", day:"2026-10-26")
        precondition(prayerLog.wasPerformed(prayer:"asr", day:"2026-10-26"))
        precondition(!prayerLog.wasPerformed(prayer:"asr", day:"2026-10-27"))
        prayerLog.setPerformed(false, prayer:"asr", day:"2026-10-26")
        precondition(!prayerLog.wasPerformed(prayer:"asr", day:"2026-10-26"))
        print("PASS: 10 templates, approved iqama, location fallback, Quran fallback, daily reset, explicit khatma, binary prayer log")
    }
}
