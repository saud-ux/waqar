import Foundation

/// Sky of the «حلقة الصلاة القادمة» widget (D121, 2026-11-26). The sky and the sun follow the
/// CLOCK, never the name of the next prayer: right after the Dhuhr adhan the widget already counts
/// down to Asr, yet the sun is still overhead. Approved from the
/// [sun-follows-the-clock demo](https://claude.ai/artifact/RmuTaTyPrfQfH4nRbX8h1v).
///
/// The sun's height comes from the day's own stored times only (sunrise, Dhuhr, Maghrib), with no
/// latitude: for a sun whose half-day arc is H0 (Dhuhr→Maghrib in minutes × 0.25°), the ratio
/// sin(altitude) / sin(altitude at noon) = (cos H − cos H0) / (1 − cos H0), where H is the hour
/// angle from Dhuhr. Decorative, not an astronomical reading.
public struct WaqarWidgetSkyClock: Equatable, Sendable {
    /// An sRGB colour as 0…1 components, so the core stays free of SwiftUI.
    public struct RGB: Equatable, Sendable {
        public let r: Double, g: Double, b: Double, a: Double
        public init(_ hex: UInt32, alpha: Double = 1) {
            r = Double((hex >> 16) & 0xFF) / 255
            g = Double((hex >> 8) & 0xFF) / 255
            b = Double(hex & 0xFF) / 255
            a = alpha
        }
        init(r: Double, g: Double, b: Double, a: Double) { self.r = r; self.g = g; self.b = b; self.a = a }
        func mixed(with other: RGB, _ f: Double) -> RGB {
            RGB(r: r + (other.r - r) * f, g: g + (other.g - g) * f, b: b + (other.b - b) * f, a: a + (other.a - a) * f)
        }
    }

    public struct Sun: Equatable, Sendable {
        /// Position in the 0…1 square of the widget, in SCREEN terms (x = 0 is the left edge):
        /// it rises at the left and sets at the right, over the skyline's minaret.
        public let x: Double
        public let y: Double
        /// 0 on the horizon … 1 at Dhuhr.
        public let height: Double
        public let color: RGB
    }

    /// Four gradient stops, top to bottom.
    public let skyStops: [RGB]
    public let city: RGB
    /// 0 (day) … 1 (full night).
    public let stars: Double
    public let sun: Sun?
    /// Cream ring during the golden hour and dusk, light gold otherwise (D121 demo).
    public let creamRing: Bool

    /// Key times of one local day, as minutes since that day's midnight.
    struct Day: Equatable {
        let fajr: Double, sunrise: Double, dhuhr: Double, asr: Double, maghrib: Double, isha: Double
    }

    /// nil when the day lacks any of the six times; the widget then keeps its earlier sky.
    public init?(at date: Date, day: WaqarWidgetPrayerDay?, timeZone: TimeZone) {
        guard let day, let sunrise = day.sunrise else { return nil }
        func time(_ name: String) -> Date? { day.prayers.first { $0.name == name }?.time }
        guard let fajr = time("الفجر"), let dhuhr = time("الظهر"), let asr = time("العصر"),
              let maghrib = time("المغرب"), let isha = time("العشاء") else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let midnight = calendar.startOfDay(for: dhuhr)
        let m = { (d: Date) in d.timeIntervalSince(midnight) / 60 }
        let d = Day(fajr: m(fajr), sunrise: m(sunrise), dhuhr: m(dhuhr), asr: m(asr), maghrib: m(maghrib), isha: m(isha))
        guard d.fajr < d.sunrise, d.sunrise < d.dhuhr, d.dhuhr < d.asr, d.asr < d.maghrib, d.maghrib < d.isha else { return nil }
        self.init(minute: m(date), day: d)
    }

    init(minute t: Double, day d: Day) {
        let sky = Self.sky(at: t, day: d)
        skyStops = sky.stops
        city = sky.city
        stars = sky.stars
        sun = Self.sun(at: t, day: d)
        creamRing = t >= d.asr + 30 && t < d.maghrib + 40
    }

    // MARK: Sun

    /// 0 on the horizon … 1 at Dhuhr; negative below the horizon.
    static func height(at t: Double, day d: Day) -> Double {
        let halfDay = t < d.dhuhr ? d.dhuhr - d.sunrise : d.maghrib - d.dhuhr
        let rad = Double.pi / 180
        let h0 = min(halfDay * 0.25, 179) * rad
        let h = abs(t - d.dhuhr) * 0.25 * rad
        return (cos(h) - cos(h0)) / (1 - cos(h0))
    }

    static func sun(at t: Double, day d: Day) -> Sun? {
        let e = height(at: t, day: d)
        // Shown from a few minutes before sunrise until just after Maghrib, sinking behind the skyline.
        guard t > d.sunrise - 8, t < d.maghrib + 6, e > -0.06 else { return nil }
        let up = max(0, e)
        let p = min(1, max(0, (t - d.sunrise) / (d.maghrib - d.sunrise)))
        // White-yellow high in the sky, gold after Asr, orange on the horizon.
        let afternoon = t > d.asr ? min(1, (t - d.asr) / (d.maghrib - d.asr) * 1.6) : 0
        var color = RGB(0xFFF6D2).mixed(with: RGB(0xF8D46A), afternoon)
        if up < 0.18 { color = color.mixed(with: RGB(0xFFA866), 1 - up / 0.18) }
        // 158-pt widget: x from 22 to 136, y from 134 (horizon) to −4 (just above the top edge).
        return Sun(x: (22 + 114 * p) / 158, y: (134 - up * 138) / 158, height: up, color: color)
    }

    // MARK: Sky

    private struct Key {
        let minute: Double
        let stops: [RGB]
        let city: RGB
        let stars: Double
        init(_ minute: Double, _ stops: [UInt32], city: UInt32, _ alpha: Double, stars: Double) {
            self.minute = minute
            self.stops = stops.map { RGB($0) }
            self.city = RGB(city, alpha: alpha)
            self.stars = stars
        }
    }

    private static func frames(_ d: Day) -> [Key] {
        let night: [UInt32] = [0x0E1630, 0x1B2B4A, 0x2E3560, 0x4A4470]
        return [
            Key(0, night, city: 0x101628, 0.88, stars: 1),
            Key(d.fajr, [0x0F1A38, 0x1F2550, 0x3B3A6A, 0x5E4E7A], city: 0x161A30, 0.88, stars: 0.95),
            Key(d.sunrise - 15, [0x0F1A38, 0x36396A, 0x9A7896, 0xE6B097], city: 0x1E2440, 0.85, stars: 0.5),
            Key(d.sunrise + 25, [0x3A73A0, 0x6FA2C6, 0xB9D3DF, 0xEED8B8], city: 0x344E48, 0.78, stars: 0),
            Key(max(d.sunrise + 26, min(480, d.dhuhr - 1)), [0x2A6896, 0x4A8BBA, 0x8FBCD8, 0xCFE3EA], city: 0x3A5A4A, 0.75, stars: 0),
            Key(d.asr, [0x2E6A96, 0x5592BE, 0x9DC2D6, 0xD9E4DE], city: 0x3C5848, 0.75, stars: 0),
            Key(max(d.asr + 1, d.maghrib - 45), [0x3E719A, 0x8EA9B4, 0xDCC88E, 0xEEC877], city: 0x4E4A34, 0.78, stars: 0),
            Key(d.maghrib, [0x2A2A4E, 0x7A4A64, 0xD7775A, 0xF2B36E], city: 0x3A2A3A, 0.85, stars: 0),
            Key(min(d.maghrib + 40, d.isha - 1), [0x1B2B4A, 0x3B3F6E, 0x7A5A80, 0xB07A86], city: 0x181C34, 0.85, stars: 0.5),
            Key(d.isha, [0x1B2B4A, 0x2E3560, 0x3B3F6E, 0x8E6A86], city: 0x0F1A2E, 0.85, stars: 1),
            Key(1440, night, city: 0x101628, 0.88, stars: 1),
        ]
    }

    static func sky(at t: Double, day d: Day) -> (stops: [RGB], city: RGB, stars: Double) {
        let table = frames(d)
        let t = min(max(t, 0), 1440)
        guard let upper = table.firstIndex(where: { $0.minute > t }), upper > 0 else {
            let last = table[table.count - 1]
            return (last.stops, last.city, last.stars)
        }
        let a = table[upper - 1], b = table[upper]
        let f = b.minute > a.minute ? min(1, max(0, (t - a.minute) / (b.minute - a.minute))) : 0
        return (zip(a.stops, b.stops).map { $0.mixed(with: $1, f) }, a.city.mixed(with: b.city, f), a.stars + (b.stars - a.stars) * f)
    }
}
