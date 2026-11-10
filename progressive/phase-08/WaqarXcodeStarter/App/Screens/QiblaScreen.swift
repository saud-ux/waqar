import SwiftUI
import CoreLocation
import WaqarPrayerCore
import WaqarPresentationCore

/// Qibla ring (owner, 2026-11-04, D39, option «C2» developed; mockups in
/// docs/design-proposals/2026-11-04-access-qibla-settings/): a gold needle carrying the Kaaba turns to
/// the Qibla inside a ring with a ±5° target zone at the top; aligned, the ring fills green and the
/// phone taps once. Replaces the «المحراب» niche of 2026-11-02.
/// A direction is never invented: the numeric bearing requires a resolved place, while live
/// alignment requires an accurate true-north reading from the device.
struct QiblaScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.dismiss) private var dismiss
    /// false when Qibla is a tab of its own (D23): there is nothing to go back to.
    var showsBack = true
    @StateObject private var compass = WaqarQiblaHeadingProvider()

    private typealias P = WaqarHorizonPalette

    private var bearing: Double? {
        guard let place = session.place else { return nil }
        return WaqarQiblaBearing.bearing(latitude: place.latitude, longitude: place.longitude)
    }

    private var distanceText: String? {
        guard let place = session.place,
              let km = WaqarQiblaBearing.distanceKm(latitude: place.latitude, longitude: place.longitude) else { return nil }
        let rounded = km >= 100 ? Int((km / 10).rounded()) * 10 : Int(km.rounded())
        return "\(WaqarArabic.digits(rounded)) كم"
    }

    private var accurateHeading: Double? {
        compass.headingAccuracy >= 0 && compass.headingAccuracy <= 20
            ? compass.trueHeading : nil
    }

    /// Positive: the Kaaba is to the right of where the top of the phone points.
    private var deviation: Double? {
        guard let bearing, let heading = accurateHeading else { return nil }
        return WaqarQiblaBearing.shortestAngle(between: bearing, and: heading)
    }

    private var aligned: Bool { deviation.map { abs($0) <= 5 } ?? false }

    private var statusTitle: String {
        guard bearing != nil else { return "حدّد موقعك لتحديد القبلة" }
        if aligned { return "أنت الآن باتجاه القبلة" }
        guard let deviation else { return "تم حساب اتجاه القبلة" }
        return deviation > 0 ? "الكعبة إلى يمينك" : "الكعبة إلى يسارك"
    }

    /// «استدر يمينًا ٢٤°»; the degrees are isolated so the sign stays after the number.
    private var turnText: String? {
        guard let deviation, !aligned else { return nil }
        let degrees = "\u{2066}\(WaqarArabic.digits(Int(abs(deviation).rounded())))°\u{2069}"
        return (deviation > 0 ? "استدر يمينًا " : "استدر يسارًا ") + degrees
    }

    private var statusExplanation: String {
        guard bearing != nil else { return "اختر مدينتك أو فعّل الموقع من إعدادات الصلاة." }
        if !CLLocationManager.headingAvailable() {
            return "حساس الاتجاه غير متاح. الزاوية محسوبة من المدينة، وليست توجيهًا حيًا."
        }
        if accurateHeading == nil {
            return "للمحاذاة الحية أبعد الهاتف عن المعادن وحرّكه بهدوء للمعايرة."
        }
        if aligned { return "المحاذاة تقريبية وقد تتأثر بالمجالات المغناطيسية." }
        return "أمسك الهاتف مستويًا ثم استدر حتى يصل السهم إلى أعلى الحلقة وتستقر الكعبة فيه."
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                header
                    .padding(.top, 8)

                Label(session.city ?? "الموقع غير محدد", systemImage: "location.fill")
                    .font(.subheadline)
                    .foregroundStyle(P.muted)
                    .padding(.top, 6)
                    .accessibilityIdentifier("qibla.city")

                WaqarQiblaRing(deviation: deviation, hasBearing: bearing != nil, aligned: aligned)
                    .frame(maxWidth: 300)
                    .padding(.top, 22)
                    .accessibilityIdentifier("qibla.compass")

                VStack(spacing: 4) {
                    Text(statusTitle)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(P.ink)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("qibla.status")
                    if let turnText {
                        Text(turnText)
                            .font(.headline)
                            .foregroundStyle(P.gold)
                            .accessibilityIdentifier("qibla.turn")
                    } else if aligned {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.title3)
                            .foregroundStyle(P.accent)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.top, 18)

                HStack(spacing: 12) {
                    fact(title: "اتجاه القبلة") {
                        if let bearing {
                            Text("\u{2066}\(WaqarArabic.digits(Int(bearing.rounded())))°\u{2069}")
                                .accessibilityIdentifier("qibla.bearing")
                                .accessibilityLabel("زاوية اتجاه القبلة")
                                .accessibilityValue("\(Int(bearing.rounded())) درجة من الشمال الحقيقي")
                        } else {
                            Text("—°")
                                .accessibilityIdentifier("qibla.bearingUnavailable")
                        }
                    }
                    fact(title: "المسافة إلى مكة") { Text(distanceText ?? "—") }
                }
                .padding(.top, 20)

                Text(statusExplanation)
                    .font(.footnote)
                    .foregroundStyle(P.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.top, 16)
                    .accessibilityIdentifier("qibla.guidance")

                if session.place == nil {
                    NavigationLink {
                        CityPickerView()
                    } label: {
                        Label("اختيار المدينة", systemImage: "location")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(P.onAccent)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 12)
                            .background(P.accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 14)
                    .accessibilityIdentifier("qibla.chooseCity")
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .background(P.page.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.success, trigger: aligned) { wasAligned, isAligned in !wasAligned && isAligned }
        .onAppear { compass.start() }
        .onDisappear { compass.stop() }
    }

    private func fact<Value: View>(title: String, @ViewBuilder value: () -> Value) -> some View {
        VStack(spacing: 2) {
            value()
                .font(.title3.weight(.bold))
                .foregroundStyle(P.ink)
            Text(title)
                .font(.caption)
                .foregroundStyle(P.muted)
        }
        .frame(maxWidth: .infinity, minHeight: 64)
        .background(P.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    /// As a tab the title is large and leading, like «القرآن» and «المزيد»; pushed from another
    /// screen it stays centred beside the back button (2026-11-10).
    @ViewBuilder private var header: some View {
        if showsBack {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.right")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(P.accent)
                        .frame(width: 44, height: 44)
                        .background(P.card, in: Circle())
                }
                .accessibilityLabel("رجوع")
                Spacer(minLength: 0)
                title.font(.title2.weight(.bold))
                Spacer(minLength: 0)
                Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
            }
        } else {
            title
                .font(.largeTitle.weight(.bold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 4)
                .padding(.top, 4)
        }
    }

    private var title: some View {
        Text("القبلة")
            .foregroundStyle(P.ink)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier("qibla.title")
    }
}

/// True-bearing formula on a sphere, relative to geographic north.
/// This uses the Kaaba's geographic coordinates only; no angle is hard-coded for a city.
enum WaqarQiblaBearing {
    static let kaabaLatitude = 21.422487
    static let kaabaLongitude = 39.826206

    static func bearing(latitude: Double, longitude: Double) -> Double? {
        guard latitude.isFinite, longitude.isFinite,
              (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        let lat1 = latitude * .pi / 180
        let lat2 = kaabaLatitude * .pi / 180
        let delta = (kaabaLongitude - longitude) * .pi / 180
        let y = sin(delta) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(delta)
        guard abs(x) + abs(y) > 1e-12 else { return nil }
        return normalize(atan2(y, x) * 180 / .pi)
    }

    /// Great-circle distance to the Kaaba in kilometres (mean Earth radius 6371 km).
    static func distanceKm(latitude: Double, longitude: Double) -> Double? {
        guard latitude.isFinite, longitude.isFinite,
              (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        let lat1 = latitude * .pi / 180, lat2 = kaabaLatitude * .pi / 180
        let dLat = lat2 - lat1, dLon = (kaabaLongitude - longitude) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2) + cos(lat1) * cos(lat2) * sin(dLon / 2) * sin(dLon / 2)
        return 6371 * 2 * atan2(a.squareRoot(), (1 - a).squareRoot())
    }

    static func normalize(_ degrees: Double) -> Double {
        (degrees.truncatingRemainder(dividingBy: 360) + 360)
            .truncatingRemainder(dividingBy: 360)
    }

    static func shortestAngle(between target: Double, and heading: Double) -> Double {
        let angle = normalize(target - heading)
        return angle > 180 ? angle - 360 : angle
    }
}

/// Only the compass heading is read. Location authorization is controlled by the existing
/// WAQAR location settings; this object never prompts or stores device position.
@MainActor
final class WaqarQiblaHeadingProvider: NSObject, ObservableObject, @preconcurrency CLLocationManagerDelegate {
    @Published private(set) var trueHeading: Double?
    @Published private(set) var headingAccuracy: Double = -1
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.headingFilter = 1.5
    }

    func start() {
        guard CLLocationManager.headingAvailable() else { return }
        manager.startUpdatingHeading()
    }

    func stop() {
        manager.stopUpdatingHeading()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let accuracy = newHeading.headingAccuracy
        headingAccuracy = accuracy
        trueHeading = accuracy >= 0 && newHeading.trueHeading >= 0
            ? WaqarQiblaBearing.normalize(newHeading.trueHeading) : nil
    }

    func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool {
        true
    }
}

/// Qibla ring (owner, 2026-11-04, option «C2»): a calm track ring with a gold target marker at the
/// top, and a single gold needle carrying the Kaaba that turns to the Qibla. When the needle reaches
/// the top the ring fills green — the phone is aligned. Drawn left-to-right so SwiftUI's RTL layout
/// never mirrors the rotation.
private struct WaqarQiblaRing: View {
    let deviation: Double?
    let hasBearing: Bool
    let aligned: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private typealias P = WaqarHorizonPalette

    /// The live tolerance: within ±5° the phone counts as aligned, so the top zone is drawn that wide.
    private static let toleranceDegrees: Double = 5

    var body: some View {
        GeometryReader { geometry in
            let s = min(geometry.size.width, geometry.size.height)
            ZStack {
                dial(s: s)
                if aligned {
                    Circle().fill(P.accent.opacity(0.08)).padding(s * 0.12)
                    Circle().stroke(P.accent.opacity(0.25), lineWidth: s * 0.01).padding(s * 0.12)
                }
                if hasBearing {
                    needle(s: s)
                        .rotationEffect(.degrees(min(max(deviation ?? 0, -180), 180)))
                        .opacity(deviation == nil ? 0.4 : 1)
                        .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.72), value: deviation)
                }
                hub(s: s)
            }
            .frame(width: s, height: s)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        // Geometry only, like the Kaaba cube: never mirrored by the RTL layout.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("بوصلة اتجاه القبلة")
        .accessibilityValue(!hasBearing ? "الاتجاه غير متاح قبل تحديد الموقع" :
            deviation == nil ? "تم حساب الاتجاه، في انتظار قراءة الشمال الحقيقي" :
            aligned ? "الهاتف بمحاذاة القبلة تقريبًا" : "استدر حتى يصل السهم إلى أعلى الحلقة")
    }

    /// Track ring, fine degree ticks, and the green tolerance zone at the top (the target to reach).
    private func dial(s: CGFloat) -> some View {
        Canvas { context, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let lw = s * 0.05
            let r = (s - lw) / 2
            func point(_ radius: CGFloat, _ degrees: Double) -> CGPoint {
                let a = degrees * .pi / 180
                return CGPoint(x: c.x + radius * sin(a), y: c.y - radius * cos(a))
            }
            // Base ring.
            let ringRect = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
            context.stroke(Path(ellipseIn: ringRect), with: .color(aligned ? P.accent : P.track), lineWidth: lw)
            // Degree ticks every 6°, longer every 30°.
            let tickTop = r - lw * 0.5 - s * 0.008
            for i in 0..<60 {
                let major = i % 5 == 0
                let len = (major ? s * 0.032 : s * 0.018)
                var path = Path()
                path.move(to: point(tickTop, Double(i) * 6))
                path.addLine(to: point(tickTop - len, Double(i) * 6))
                context.stroke(path, with: .color(P.muted.opacity(major ? 0.45 : 0.22)),
                               lineWidth: major ? 1.6 : 1)
            }
            // Tolerance zone at twelve o'clock (±tolerance): where the needle should land.
            var zone = Path()
            zone.addArc(center: c, radius: r,
                        startAngle: .degrees(-90 - Self.toleranceDegrees),
                        endAngle: .degrees(-90 + Self.toleranceDegrees), clockwise: false)
            context.stroke(zone, with: .color(aligned ? P.accent : P.gold),
                           style: StrokeStyle(lineWidth: lw, lineCap: .round))
        }
    }

    /// Centre hub: an accent disc with a cream ring.
    private func hub(s: CGFloat) -> some View {
        Circle()
            .fill(P.accent)
            .frame(width: s * 0.1, height: s * 0.1)
            .overlay(Circle().stroke(P.onAccent, lineWidth: s * 0.014))
            .shadow(color: WaqarHorizonPalette.shadow.opacity(0.18), radius: 3, y: 1)
    }

    /// Gold needle pointing up (to the target) with the Kaaba at its tip, a tapered tail, and a soft
    /// glow behind the Kaaba as it nears the top.
    private func needle(s: CGFloat) -> some View {
        ZStack {
            Capsule()
                .fill(LinearGradient(colors: [P.gold.opacity(0.35), P.gold], startPoint: .bottom, endPoint: .top))
                .frame(width: s * 0.028, height: s * 0.56)
                .offset(y: -s * 0.02)
            Image(systemName: "arrowtriangle.up.fill")
                .font(.system(size: s * 0.095, weight: .bold))
                .foregroundStyle(P.gold)
                .offset(y: -s * 0.305)
            if aligned {
                Circle().fill(Color(hex: 0xFFD98A).opacity(0.5))
                    .frame(width: s * 0.2, height: s * 0.2)
                    .blur(radius: s * 0.03)
                    .offset(y: -s * 0.4)
            }
            WaqarKaabaCube()
                .frame(width: s * 0.13, height: s * 0.16)
                .offset(y: -s * 0.4)
                .shadow(color: WaqarHorizonPalette.shadow.opacity(0.22), radius: 2, y: 1)
            Circle().fill(P.gold).frame(width: s * 0.045, height: s * 0.045).offset(y: s * 0.26)
        }
        .frame(width: s, height: s)
    }
}

/// An original drawing of the Kaaba as a small cube with its gold band; no copied artwork.
private struct WaqarKaabaCube: View {
    var body: some View {
        Canvas { context, size in
            // Design units: x −16…16, y −20…22.
            let unit = min(size.width / 34, size.height / 44)
            let origin = CGPoint(x: size.width / 2, y: size.height / 2 - unit)
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: origin.x + x * unit, y: origin.y + y * unit) }
            func shape(_ points: [(CGFloat, CGFloat)]) -> Path {
                var path = Path()
                path.addLines(points.map { point($0.0, $0.1) })
                path.closeSubpath()
                return path
            }
            let gold = Color(hex: 0xD8BD84)
            let cube = shape([(-16, -12), (0, -20), (16, -12), (16, 14), (0, 22), (-16, 14)])
            context.fill(cube, with: .color(Color(hex: 0x141A19)))
            context.stroke(cube, with: .color(gold), lineWidth: 1.2)
            var ridge = Path()
            ridge.addLines([point(-16, -12), point(0, -4), point(16, -12)])
            ridge.move(to: point(0, -4))
            ridge.addLine(to: point(0, 22))
            context.stroke(ridge, with: .color(gold.opacity(0.7)), lineWidth: 1)
            context.fill(shape([(-16, -6), (0, 2), (16, -6), (16, -2), (0, 6), (-16, -2)]), with: .color(Color(hex: 0xC9A45C)))
        }
        .accessibilityHidden(true)
    }
}
