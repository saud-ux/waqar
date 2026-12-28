import SwiftUI
import WaqarAdhkarCore
import WaqarPrayerCore
import WaqarPresentationCore
import WaqarWords

/// Ramadan (D30, 2026-11-03): owner's choice from the [Ramadan demo](https://claude.ai/artifact/LLefpuPA2NGsm1omaqKvci).
/// Home turns into Ramadan mode during the Hijri month (option د), and «المزيد ← رمضان» opens the
/// fasting board (option أ) with the khatma plan (option ج).
///
/// Times are the user's computed prayer times. Suhoor ends at the fajr adhan and iftar is at maghrib.
/// No «إمساك» time is invented, because Umm al-Qura publishes none. The month follows the app's Hijri
/// calendar, including the user's day correction (D29).
enum WaqarRamadan {
    /// Where the day stands for a fasting person: what is next and when.
    struct Phase {
        enum Kind { case suhoor, fasting, afterIftar }
        let kind: Kind
        let target: Date
        /// Fraction of today's fast already done (fajr → maghrib), 0…1; nil outside the fast.
        let fastFraction: Double?

        var title: String {
            switch kind {
            case .suhoor: return tr("وقت السحور")
            case .fasting: return tr("صائم")
            case .afterIftar: return tr("بعد الإفطار")
            }
        }
        var countdownLabel: String {
            switch kind {
            case .fasting: return tr("تبقى على الإفطار")
            case .suhoor, .afterIftar: return tr("تبقى على أذان الفجر")
            }
        }
    }

    /// The phase from today's and tomorrow's computed times; nil without a place.
    static func phase(now: Date, days: [WaqarPrayerDay], timeZone: TimeZone) -> Phase? {
        let todayKey = WaqarPrayerDay.dayString(for: now, timeZone: timeZone)
        guard let index = days.firstIndex(where: { $0.localDay == todayKey }),
              let fajr = days[index].times[.fajr], let maghrib = days[index].times[.maghrib] else { return nil }
        if now < fajr { return Phase(kind: .suhoor, target: fajr, fastFraction: nil) }
        if now < maghrib {
            let done = now.timeIntervalSince(fajr) / maghrib.timeIntervalSince(fajr)
            return Phase(kind: .fasting, target: maghrib, fastFraction: min(1, max(0, done)))
        }
        guard index + 1 < days.count, let next = days[index + 1].times[.fajr] else { return nil }
        return Phase(kind: .afterIftar, target: next, fastFraction: nil)
    }

    /// The Ramadan day (1…30) today, or nil outside Ramadan. A preview day can be forced in Debug
    /// builds with the launch argument `-waqar.ramadan.preview N` (UI tests and screenshots).
    static func day(now: Date, timeZone: TimeZone) -> (day: Int, year: Int)? {
        let today = WaqarHijriCalendar(timeZone: timeZone).day(now)
        #if DEBUG
        let preview = UserDefaults.standard.integer(forKey: "waqar.ramadan.preview")
        if (1...30).contains(preview) { return (preview, today.year) }
        #endif
        return today.month == 9 ? (today.day, today.year) : nil
    }

    /// Days until 1 Ramadan, and that day, when Ramadan is not running.
    static func untilRamadan(now: Date, timeZone: TimeZone) -> (days: Int, start: WaqarHijriCalendar.Day)? {
        let model = WaqarHijriCalendar(timeZone: timeZone)
        let today = model.calendar.startOfDay(for: now)
        for offset in 0..<400 {
            guard let date = model.calendar.date(byAdding: .day, value: offset, to: today) else { continue }
            let day = model.day(date)
            if day.month == 9, day.day == 1 { return (offset, day) }
        }
        return nil
    }

    /// «02:47:30» with Arabic-Indic digits.
    static func countdown(to target: Date, now: Date) -> String {
        let seconds = max(0, Int(target.timeIntervalSince(now)))
        return WaqarArabic.digits(String(format: "%02d:%02d:%02d", seconds / 3600, seconds % 3600 / 60, seconds % 60))
    }

    // MARK: Khatma plan

    /// Pages per day for 1, 2 or 3 khatmas in the month.
    static func pagesPerDay(plan: Int) -> Double { 604 * Double(plan) / 30 }

    /// The day's wird as mushaf pages (wrapping after page 604 for plans of more than one khatma).
    static func wird(day: Int, plan: Int) -> (from: Int, to: Int, count: Int) {
        let per = pagesPerDay(plan: plan)
        let start = Int((per * Double(day - 1)).rounded())
        let end = Int((per * Double(day)).rounded())
        return (start % 604 + 1, (end - 1) % 604 + 1, end - start)
    }

    /// The iftar supplication from the approved Hisn al-Muslim data (D16), verbatim; nil if not released.
    static var iftarDua: String? {
        let entries = WaqarContentCatalogs.sharedAdhkar?.entries ?? []
        guard let item = WaqarLook.ids(.iftar, own: ["IFTAR_H176"]).lazy.compactMap({ id in
            entries.first { $0.id == id && $0.mayPublish(verifiedQuranCorpus: false) }
        }).first else { return nil }
        let text = (item.segments?.compactMap(\.text).joined() ?? item.bodyAr ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}

/// Ramadan records kept on the device: tarawih and finished wird per Ramadan day, by Hijri year, and
/// the khatma plan. Fasting days are the session's own (they drive the iftar reminder).
@MainActor
final class WaqarRamadanStore: ObservableObject {
    static let shared = WaqarRamadanStore()

    private struct Year: Codable { var tarawih: Set<Int> = []; var wird: Set<Int> = [] }
    private let defaults: UserDefaults
    private let logKey = "waqar.ramadan.log"
    private let planKey = "waqar.ramadan.plan"
    @Published private var years: [String: Year] = [:]
    @Published var plan: Int { didSet { defaults.set(plan, forKey: planKey) } }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.integer(forKey: planKey)
        plan = (1...3).contains(saved) ? saved : 1
        if let data = defaults.data(forKey: logKey), let decoded = try? JSONDecoder().decode([String: Year].self, from: data) {
            years = decoded
        }
    }

    func prayedTarawih(year: Int, day: Int) -> Bool { years[String(year)]?.tarawih.contains(day) ?? false }
    func finishedWird(year: Int, day: Int) -> Bool { years[String(year)]?.wird.contains(day) ?? false }
    func wirdDays(year: Int) -> Int { years[String(year)]?.wird.count ?? 0 }

    func toggleTarawih(year: Int, day: Int) { update(year) { $0.tarawih.formSymmetricDifference([day]) } }
    func toggleWird(year: Int, day: Int) { update(year) { $0.wird.formSymmetricDifference([day]) } }

    private func update(_ year: Int, _ change: (inout Year) -> Void) {
        var entry = years[String(year)] ?? Year()
        change(&entry)
        years[String(year)] = entry
        if let data = try? JSONEncoder().encode(years) { defaults.set(data, forKey: logKey) }
    }
}

// MARK: - Shared visuals

/// Night sky with a softly swinging lantern, used by the Home card and the Ramadan screen.
struct WaqarRamadanNight<Content: View>: View {
    var compact = false
    @ViewBuilder var content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var swing = false

    var body: some View {
        content
            .foregroundStyle(WaqarHorizonPalette.onHero)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(compact ? 16 : 18)
            .background {
                ZStack(alignment: .topLeading) {
                    RadialGradient(colors: [Color(hex: 0x2B4E66), Color(hex: 0x14283A), Color(hex: 0x0D1B28)],
                                   center: UnitPoint(x: 0.85, y: 0), startRadius: 10, endRadius: 420)
                    Canvas { context, size in
                        var seed: UInt64 = 0xA11A
                        for _ in 0..<26 {
                            seed = seed &* 6364136223846793005 &+ 1442695040888963407
                            let x = CGFloat(seed >> 33 & 0xFFFF) / 65535 * size.width
                            seed = seed &* 6364136223846793005 &+ 1442695040888963407
                            let y = CGFloat(seed >> 33 & 0xFFFF) / 65535 * size.height * 0.7
                            context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.6, height: 1.6)), with: .color(.white.opacity(0.6)))
                        }
                    }
                    if !compact {
                        WaqarLantern()
                            .frame(width: 30, height: 56)
                            .rotationEffect(.degrees(swing ? 4 : -4), anchor: .top)
                            .padding(.leading, 22)
                            .offset(y: -4)
                    }
                }
                .accessibilityHidden(true)
            }
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .shadow(color: Color(hex: 0x0E2621).opacity(0.22), radius: 14, y: 8)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 2.5).repeatForever(autoreverses: true)) { swing = true }
            }
    }
}

/// A small fanous: brass cap, glowing glass and a drop.
struct WaqarLantern: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let brass = Color(hex: 0xE3C995)
            var line = Path(); line.move(to: CGPoint(x: w / 2, y: 0)); line.addLine(to: CGPoint(x: w / 2, y: h * 0.14))
            context.stroke(line, with: .color(brass), lineWidth: 1.2)
            context.fill(Path(CGRect(x: w * 0.3, y: h * 0.14, width: w * 0.4, height: h * 0.07)), with: .color(brass))
            var glass = Path()
            glass.move(to: CGPoint(x: w * 0.22, y: h * 0.21))
            glass.addLine(to: CGPoint(x: w * 0.78, y: h * 0.21))
            glass.addQuadCurve(to: CGPoint(x: w / 2, y: h * 0.66), control: CGPoint(x: w * 0.86, y: h * 0.56))
            glass.addQuadCurve(to: CGPoint(x: w * 0.22, y: h * 0.21), control: CGPoint(x: w * 0.14, y: h * 0.56))
            context.fill(glass, with: .color(Color(hex: 0xF6E2B0)))
            context.fill(Path(ellipseIn: CGRect(x: w * 0.4, y: h * 0.33, width: w * 0.2, height: w * 0.2)), with: .color(Color(hex: 0xFFF6DD)))
            var drop = Path()
            drop.move(to: CGPoint(x: w * 0.36, y: h * 0.66)); drop.addLine(to: CGPoint(x: w * 0.64, y: h * 0.66))
            drop.addLine(to: CGPoint(x: w / 2, y: h * 0.8)); drop.closeSubpath()
            context.fill(drop, with: .color(brass))
        }
        .shadow(color: Color(hex: 0xF6E2B0).opacity(0.7), radius: 8)
        .accessibilityHidden(true)
    }
}
