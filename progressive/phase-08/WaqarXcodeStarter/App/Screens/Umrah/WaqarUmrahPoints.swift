import Foundation

/// D243 `umrah_points`: the four places the Umrah counters measure from. The panel's point is used only within
/// 5 m of the app's own (a better survey, never another place); otherwise, or when missing, the app's own.
struct WaqarUmrahPoints: Equatable {
    struct Point: Equatable {
        let lat: Double
        let lon: Double
    }

    static let key = "umrah_points"
    static let maxShiftMetres = 5.0

    var blackStone: Point
    var greenLight: Point
    var safa: Point
    var marwa: Point

    /// The panel's value of each point, kept only near `own`'s.
    static func decode(_ value: Any?, own: WaqarUmrahPoints) -> WaqarUmrahPoints {
        guard let fields = value as? [String: Any] else { return own }
        func point(_ name: String, _ mine: Point) -> Point {
            guard let place = fields[name] as? [String: Any],
                  let lat = number(place["lat"]), let lon = number(place["lon"]) else { return mine }
            let found = Point(lat: lat, lon: lon)
            return metres(found, mine) <= maxShiftMetres ? found : mine
        }
        return WaqarUmrahPoints(blackStone: point("black_stone", own.blackStone), greenLight: point("green_light", own.greenLight),
                                safa: point("safa", own.safa), marwa: point("marwa", own.marwa))
    }

    private static func number(_ value: Any?) -> Double? {
        guard let number = value as? NSNumber, WaqarRemoteConfig.flag(number) == nil, number.doubleValue.isFinite else { return nil }
        return number.doubleValue
    }

    /// Metres between two nearby points (flat, as the counters measure).
    static func metres(_ a: Point, _ b: Point) -> Double {
        let north = (a.lat - b.lat) * 110_748.0
        let east = (a.lon - b.lon) * 111_320.0 * cos(b.lat * .pi / 180)
        return hypot(north, east)
    }
}
