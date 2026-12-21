import SwiftUI
import WaqarPrayerCore
import WaqarWords

/// The colours of «الموقع» only (D222): the settings pages' olive night, and warm sand by day.
enum WaqarLocationSky {
    static func gradient(night: Bool) -> LinearGradient {
        night
            ? WaqarSettingsSky.gradient(night: true)
            : LinearGradient(colors: [Color(hex: 0xF1E3C9), Color(hex: 0xE2CBA2)], startPoint: .top, endPoint: .bottom)
    }
    static let onGold = Color(hex: 0x1A1407)
    static func ink(night: Bool) -> Color { night ? Color(hex: 0xF1EBDD) : Color(hex: 0x3A2A14) }
    static func muted(night: Bool) -> Color { night ? Color(hex: 0xB5B3A2) : Color(hex: 0x65512F) }
    static func gold(night: Bool) -> Color { night ? Color(hex: 0xD9B56E) : Color(hex: 0xC99A4B) }
    static func soft(night: Bool) -> Color { night ? Color.white.opacity(0.10) : Color(hex: 0xFFFAEE).opacity(0.72) }
    static func track(night: Bool) -> Color { night ? Color.white.opacity(0.12) : Color(hex: 0x5A3C0F).opacity(0.12) }

    // The map
    static func page(night: Bool) -> Color { night ? Color(hex: 0x1C2620) : Color(hex: 0xF8EEDB) }
    static func land(night: Bool) -> Color { night ? Color.white.opacity(0.09) : Color(hex: 0xF8EEDB) }
    static func edge(night: Bool) -> Color { night ? Color.white.opacity(0.42) : Color(hex: 0xB99560) }
    static func dot(night: Bool) -> Color { night ? Color.white.opacity(0.45) : Color(hex: 0xA08455) }
    static func label(night: Bool) -> Color { night ? Color(hex: 0xD9D6C6) : Color(hex: 0x65512F) }
}

/// Saudi Arabia with its main cities, and the place as a gold mark: a drawing, not a map service.
/// An arrow for the phone's own place and a dot for a chosen city; it glides when the place changes.
struct SaudiMap: View {
    let place: WaqarResolvedPlace?
    let automatic: Bool
    let night: Bool
    let pulse: Bool

    private enum Side { case middle, left, right }
    /// `x` and `y` move the name from its dot, in map units; `y` is the line the letters stand on.
    private struct City {
        let arabic: String, english: String
        let latitude: Double, longitude: Double
        let side: Side
        let x: CGFloat, y: CGFloat
        var name: String { WaqarWords.isRightToLeft ? arabic : english }
    }
    private static let cities = [
        City(arabic: "تبوك", english: "Tabuk", latitude: 28.38, longitude: 36.57, side: .middle, x: 0, y: -10),
        City(arabic: "حائل", english: "Hail", latitude: 27.52, longitude: 41.69, side: .middle, x: 0, y: -10),
        City(arabic: "بريدة", english: "Buraydah", latitude: 26.33, longitude: 43.97, side: .middle, x: -4, y: -10),
        City(arabic: "المدينة", english: "Madinah", latitude: 24.47, longitude: 39.61, side: .middle, x: 0, y: -10),
        City(arabic: "جدة", english: "Jeddah", latitude: 21.54, longitude: 39.17, side: .left, x: -8, y: 4),
        City(arabic: "مكة", english: "Makkah", latitude: 21.42, longitude: 39.83, side: .right, x: 10, y: 5),
        City(arabic: "الرياض", english: "Riyadh", latitude: 24.71, longitude: 46.67, side: .middle, x: 0, y: 19),
        City(arabic: "الدمام", english: "Dammam", latitude: 26.43, longitude: 50.10, side: .right, x: 12, y: 4),
        City(arabic: "أبها", english: "Abha", latitude: 18.22, longitude: 42.50, side: .right, x: 10, y: -3),
        City(arabic: "نجران", english: "Najran", latitude: 17.49, longitude: 44.13, side: .right, x: 4, y: 17),
        City(arabic: "جازان", english: "Jazan", latitude: 16.89, longitude: 42.55, side: .left, x: -9, y: 4),
    ]

    /// The border as longitude, latitude pairs (Natural Earth, public domain).
    private static let outline: [Double] = [
        42.779, 16.348, 42.65, 16.775, 42.348, 17.076, 42.271, 17.475, 41.754, 17.833, 41.221, 18.672, 40.939, 19.486,
        40.248, 20.175, 39.802, 20.339, 39.139, 21.292, 39.024, 21.987, 39.066, 22.58, 38.493, 23.688, 38.024, 24.079,
        37.484, 24.285, 37.155, 24.858, 37.209, 25.085, 36.932, 25.603, 36.64, 25.826, 36.249, 26.57, 35.64, 27.377,
        35.13, 28.063, 34.632, 28.059, 34.788, 28.607, 34.832, 28.957, 34.956, 29.357, 36.069, 29.197, 36.501, 29.505,
        36.741, 29.865, 37.504, 30.004, 37.668, 30.339, 37.999, 30.509, 37.002, 31.508, 39.005, 32.01, 39.195, 32.161,
        40.4, 31.89, 41.89, 31.19, 44.709, 29.179, 46.569, 29.099, 47.46, 29.003, 47.709, 28.526, 48.416, 28.552,
        48.808, 27.69, 49.3, 27.461, 49.471, 27.11, 50.152, 26.69, 50.213, 26.277, 50.113, 25.944, 50.24, 25.608,
        50.527, 25.328, 50.661, 25.0, 50.81, 24.755, 51.112, 24.556, 51.39, 24.627, 51.58, 24.245, 51.618, 24.014,
        52.001, 23.001, 55.007, 22.497, 55.208, 22.708, 55.667, 22.0, 55.0, 20.0, 52.0, 19.0, 49.117, 18.617,
        48.183, 18.167, 47.467, 17.117, 47.0, 16.95, 46.75, 17.283, 46.367, 17.233, 45.4, 17.333, 45.217, 17.433,
        44.063, 17.41, 43.792, 17.32, 43.381, 17.58, 43.116, 17.088, 43.218, 16.667,
    ]

    // The drawing is 408 by 312 units, and the country starts at (22, 8) in it.
    private static let width: CGFloat = 408
    private static let height: CGFloat = 312
    private static let mark: CGFloat = 13

    private static func point(_ longitude: Double, _ latitude: Double) -> CGPoint {
        CGPoint(x: 22 + (longitude - 34.5) * 0.9135 * 18.4, y: 8 + (32.3 - latitude) * 18.4)
    }

    private var shown: WaqarResolvedPlace? {
        guard let place, (16...33).contains(place.latitude), (34...56).contains(place.longitude) else { return nil }
        return place
    }

    var body: some View {
        GeometryReader { geo in
            let unit = geo.size.width / Self.width
            ZStack {
                Canvas { context, _ in draw(context, unit: unit) }
                if let shown {
                    let at = Self.point(shown.longitude, shown.latitude)
                    marker(unit: unit)
                        .position(x: at.x * unit, y: at.y * unit)
                        .animation(.spring(response: 0.7, dampingFraction: 0.8), value: shown.latitude)
                        .animation(.spring(response: 0.7, dampingFraction: 0.8), value: shown.longitude)
                }
            }
        }
        .aspectRatio(Self.width / Self.height, contentMode: .fit)
        .frame(maxWidth: 480)
        // East stays at the right: a right-to-left screen mirrored the country.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func marker(unit: CGFloat) -> some View {
        let gold = WaqarLocationSky.gold(night: night)
        let side = Self.mark * 2 * unit
        return ZStack {
            Circle()
                .fill(gold)
                .frame(width: side * 1.5, height: side * 1.5)
                .scaleEffect(pulse ? 2.2 : 0.4)
                .opacity(pulse ? 0 : 0.7)
            Circle().fill(gold).frame(width: side, height: side)
            if automatic {
                Image(systemName: "location.fill")
                    .font(.system(size: side * 0.46, weight: .bold))
                    .foregroundStyle(WaqarLocationSky.onGold)
            } else {
                Circle().fill(WaqarLocationSky.onGold).frame(width: side * 0.36, height: side * 0.36)
            }
            Circle().stroke(Color(hex: 0xFFF9EC), lineWidth: 3 * unit).frame(width: side, height: side)
        }
    }

    private func draw(_ context: GraphicsContext, unit: CGFloat) {
        let border = Path { path in
            for i in stride(from: 0, to: Self.outline.count - 1, by: 2) {
                let at = Self.point(Self.outline[i], Self.outline[i + 1])
                let scaled = CGPoint(x: at.x * unit, y: at.y * unit)
                if i == 0 { path.move(to: scaled) } else { path.addLine(to: scaled) }
            }
            path.closeSubpath()
        }
        context.fill(border, with: .color(WaqarLocationSky.land(night: night)))
        context.stroke(border, with: .color(WaqarLocationSky.edge(night: night)),
                       style: StrokeStyle(lineWidth: 1.6 * unit, lineJoin: .round))

        let here = shown.flatMap { WaqarCoordinates(latitude: $0.latitude, longitude: $0.longitude) }
        let mark = shown.map { Self.point($0.longitude, $0.latitude) }
        for city in Self.cities {
            if let here, let point = WaqarCoordinates(latitude: city.latitude, longitude: city.longitude),
               here.distanceMeters(to: point) < 60_000 { continue }
            let at = Self.point(city.longitude, city.latitude)
            // The names belong to the drawing, so they grow with it and not with the phone's text size.
            func words(_ colour: Color) -> GraphicsContext.ResolvedText {
                context.resolve(Text(city.name).font(.system(size: 12.5 * unit, weight: .medium)).foregroundStyle(colour))
            }
            let text = words(WaqarLocationSky.label(night: night))
            let room = CGSize(width: 400 * unit, height: 60 * unit)
            let size = text.measure(in: room)
            let wide = size.width / unit
            let left = at.x + city.x - (city.side == .left ? wide : city.side == .middle ? wide / 2 : 0)
            let base = at.y + city.y
            // A name under the gold mark cannot be read.
            if let mark {
                let dx = mark.x - min(max(mark.x, left), left + wide)
                let dy = mark.y - min(max(mark.y, base - 10), base + 3)
                if hypot(dx, dy) < Self.mark + 2 { continue }
            }
            let dot = CGRect(x: (at.x - 2.8) * unit, y: (at.y - 2.8) * unit, width: 5.6 * unit, height: 5.6 * unit)
            context.fill(Path(ellipseIn: dot), with: .color(WaqarLocationSky.dot(night: night)))
            let corner = CGPoint(x: left * unit, y: base * unit - text.firstBaseline(in: room))
            let halo = words(WaqarLocationSky.page(night: night))
            for step in 0..<8 {
                let angle = Double(step) * .pi / 4
                context.draw(halo, at: CGPoint(x: corner.x + cos(angle) * 1.6 * unit, y: corner.y + sin(angle) * 1.6 * unit), anchor: .topLeading)
            }
            context.draw(text, at: corner, anchor: .topLeading)
        }
    }
}
