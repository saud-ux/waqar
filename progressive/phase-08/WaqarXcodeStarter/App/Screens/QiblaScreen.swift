import SwiftUI
import CoreLocation
import WaqarPrayerCore
import WaqarPresentationCore
import WaqarWords

/// Qibla compass, option «أ» of docs/design-proposals/2026-11-10-qibla/ (owner, 2026-11-10, D47).
/// It replaces the needle ring below:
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
    @Environment(\.scenePhase) private var scenePhase

    private typealias P = WaqarHorizonPalette

    private var bearing: Double? {
        guard let place = session.place else { return nil }
        return WaqarQiblaBearing.bearing(latitude: place.latitude, longitude: place.longitude)
    }

    private var distanceText: String? {
        guard let place = session.place,
              let km = WaqarQiblaBearing.distanceKm(latitude: place.latitude, longitude: place.longitude) else { return nil }
        let rounded = km >= 100 ? Int((km / 10).rounded()) * 10 : Int(km.rounded())
        return tr("{} كم", WaqarArabic.digits(rounded))
    }

    /// Accepted up to 35° of reported uncertainty: indoors iOS often reports 20–30° while the
    /// heading is still usable, and a stricter cut-off left the compass blank much of the time.
    private var accurateHeading: Double? {
        compass.headingAccuracy >= 0 && compass.headingAccuracy <= 35
            ? compass.heading : nil
    }

    /// Positive: the Kaaba is to the right of where the top of the phone points.
    private var deviation: Double? {
        guard let bearing, let heading = accurateHeading else { return nil }
        return WaqarQiblaBearing.shortestAngle(between: bearing, and: heading)
    }

    private var aligned: Bool { deviation.map { abs($0) <= 5 } ?? false }

    private var statusTitle: String {
        guard bearing != nil else { return tr("حدّد موقعك لتحديد القبلة") }
        if aligned { return tr("أنت الآن باتجاه القبلة") }
        guard let deviation else { return tr("تم حساب اتجاه القبلة") }
        return deviation > 0 ? tr("الكعبة إلى يمينك") : tr("الكعبة إلى يسارك")
    }

    /// «استدر يمينًا 24°»; the degrees are isolated so the sign stays after the number.
    private var turnText: String? {
        guard let deviation, !aligned else { return nil }
        let degrees = "\u{2066}\(WaqarArabic.digits(Int(abs(deviation).rounded())))°\u{2069}"
        return deviation > 0 ? tr("استدر يمينًا {}", degrees) : tr("استدر يسارًا {}", degrees)
    }

    /// nil while the live guidance works: the «أمسك الهاتف مستويًا…» card was removed (owner, 2026-11-19, D81),
    /// and so was «المحاذاة تقريبية…» once aligned (owner, 2026-11-24, D84).
    private var statusExplanation: String? {
        guard bearing != nil else { return tr("اختر مدينتك أو فعّل الموقع من إعدادات الصلاة.") }
        if !CLLocationManager.headingAvailable() {
            return tr("حساس الاتجاه غير متاح. الزاوية محسوبة من المدينة، وليست توجيهًا حيًا.")
        }
        if accurateHeading == nil {
            return tr("للمحاذاة الحية أبعد الهاتف عن المعادن وحرّكه بهدوء للمعايرة.")
        }
        return nil
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header

                WaqarQiblaRing(deviation: deviation, heading: accurateHeading, bearing: bearing, aligned: aligned)
                    .frame(maxWidth: 310)
                    .padding(.top, 4)
                    .accessibilityIdentifier("qibla.compass")

                HStack(spacing: 6) {
                    if aligned {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(P.accent)
                            .accessibilityHidden(true)
                    }
                    Text(statusTitle)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(P.ink)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("qibla.status")
                }

                if WaqarLook.shows(.qiblaFacts) {
                    HStack(spacing: 10) {
                        fact(title: tr("اتجاه القبلة"), top: 0x3F8A63, bottom: 0x1F4A35) {
                            if let bearing {
                                Text(verbatim: "\u{2066}\(Int(bearing.rounded()))°\u{2069}")
                                    .accessibilityIdentifier("qibla.bearing")
                                    .accessibilityLabel(tr("زاوية اتجاه القبلة"))
                                    .accessibilityValue(tr("{} درجة من الشمال الحقيقي", Int(bearing.rounded())))
                            } else {
                                Text(verbatim: "—°")
                                    .accessibilityIdentifier("qibla.bearingUnavailable")
                            }
                        }
                        fact(title: tr("المسافة إلى مكة"), top: 0xD6A954, bottom: 0xA5742C) {
                            Text(distanceText ?? "—")
                        }
                    }
                }

                if let statusExplanation {
                HStack(alignment: .center, spacing: 10) {
                    Image(systemName: "iphone")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(P.accent)
                        .frame(width: 38, height: 38)
                        .background(P.soft, in: RoundedRectangle(cornerRadius: WaqarLook.corner(12), style: .continuous))
                        .accessibilityHidden(true)
                    Text(statusExplanation)
                        .font(.footnote)
                        .foregroundStyle(P.muted)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("qibla.guidance")
                }
                .padding(12)
                .background(P.card, in: RoundedRectangle(cornerRadius: WaqarLook.corner(20), style: .continuous))
                .shadow(color: WaqarHorizonPalette.shadow.opacity(0.07), radius: 8, y: 4)
                }

                if session.place == nil {
                    NavigationLink {
                        CityPickerView()
                    } label: {
                        Label(tr("اختيار المدينة"), systemImage: "location")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(P.onAccent)
                            .padding(.horizontal, 20)
                            .frame(minHeight: 44)
                            .background(P.accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("qibla.chooseCity")
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .background(P.page.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.success, trigger: aligned) { wasAligned, isAligned in !wasAligned && isAligned }
        .onAppear { compass.start() }
        .onDisappear { compass.stop() }
        // Back from the background (or the Control Centre) the compass is started again, so it
        // never sits blank until the tab is left and reopened.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { compass.start() } else if phase == .background { compass.stop() }
        }
    }

    /// A coloured fact tile, in the same gradients as Home's shortcut tiles (D45).
    private func fact<Value: View>(title: String, top: UInt32, bottom: UInt32,
                                   @ViewBuilder value: () -> Value) -> some View {
        let shape = RoundedRectangle(cornerRadius: WaqarLook.corner(20), style: .continuous)
        return VStack(alignment: .leading, spacing: 2) {
            value()
                .font(WaqarBrandFont.time(size: 26, relativeTo: .title2, weight: .medium,
                                          fallback: .title2.weight(.semibold).monospacedDigit()))
            Text(title)
                .font(.caption)
                .opacity(0.9)
        }
        .foregroundStyle(Color.white)
        .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background {
            shape
                .fill(LinearGradient(colors: [Color(hex: top), Color(hex: bottom)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(alignment: .topLeading) {
                    Circle().fill(Color.white.opacity(0.14))
                        .frame(width: 70, height: 70)
                        .offset(x: -22, y: -28)
                }
                .clipShape(shape)
        }
        .shadow(color: Color(hex: bottom).opacity(0.28), radius: 8, y: 5)
    }

    /// Title and city on the leading side; the turn instruction as a chip on the other (option «أ»,
    /// owner 2026-11-10). Pushed from another screen, a back button comes first.
    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            if showsBack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.backward")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(P.accent)
                        .frame(width: 44, height: 44)
                        .background(P.card, in: Circle())
                }
                .accessibilityLabel(tr("رجوع"))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(tr("القبلة"))
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(P.ink)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("qibla.title")
                // Without a place the line stays: it says why there is no direction.
                if session.city == nil || WaqarLook.shows(.qiblaCity) {
                    Label(session.city ?? tr("الموقع غير محدد"), systemImage: "location.fill")
                        .font(.subheadline)
                        .foregroundStyle(P.muted)
                        .accessibilityIdentifier("qibla.city")
                }
            }
            Spacer(minLength: 8)
            if let turnText {
                Label(turnText, systemImage: (deviation ?? 0) > 0 ? "arrow.turn.up.right" : "arrow.turn.up.left")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(P.goldInk)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 36)
                    .background(P.goldSoft, in: Capsule())
                    // The arrow is a real direction: never mirrored by the RTL layout.
                    .environment(\.layoutDirection, .leftToRight)
                    .accessibilityIdentifier("qibla.turn")
            }
        }
        .padding(.horizontal, 4)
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

/// The compass heading for the Qibla. True north needs a location fix, so while the screen is
/// open and location is ALREADY allowed, a coarse (kilometre) fix is kept running; it never
/// prompts, and the position is neither stored nor sent. Without a fix iOS reports no true
/// heading, so the magnetic heading is used instead (a few degrees off in Saudi Arabia, inside the
/// 5° alignment margin). Before 2026-11-26 the compass waited for a true heading that often never
/// came (manual city, no recent fix) and stayed blank.
@MainActor
final class WaqarQiblaHeadingProvider: NSObject, ObservableObject, @preconcurrency CLLocationManagerDelegate {
    @Published private(set) var heading: Double?
    @Published private(set) var headingAccuracy: Double = -1
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.headingFilter = 1.5
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    /// Always a clean restart: a second start without a stop can leave iOS sending nothing until
    /// the heading changes by more than the filter, so the dial looked frozen on opening.
    func start() {
        guard CLLocationManager.headingAvailable() else { return }
        manager.stopUpdatingHeading()
        manager.stopUpdatingLocation()
        manager.startUpdatingHeading()
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways: manager.startUpdatingLocation()
        default: break
        }
    }

    func stop() {
        manager.stopUpdatingHeading()
        manager.stopUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let accuracy = newHeading.headingAccuracy
        headingAccuracy = accuracy
        guard accuracy >= 0 else { heading = nil; return }
        if newHeading.trueHeading >= 0 {
            heading = WaqarQiblaBearing.normalize(newHeading.trueHeading)
        } else if newHeading.magneticHeading >= 0 {
            heading = WaqarQiblaBearing.normalize(newHeading.magneticHeading)
        } else {
            heading = nil
        }
    }

    /// The fix only lets iOS turn magnetic north into true north; nothing is kept.
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {}

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool {
        true
    }
}

/// Qibla compass (owner, 2026-11-10, option «أ»; replaces the needle ring of D39): the top of the
/// dial is where the phone points, marked by a notch. The Kaaba rides the rim at the Qibla's angle
/// from that notch, with a soft beam towards it; the centre reads how far to turn. With a live
/// heading the compass letters turn with true north. Aligned, the rim turns green.
/// Drawn left-to-right so SwiftUI's RTL layout never mirrors the rotation.
private struct WaqarQiblaRing: View {
    let deviation: Double?
    let heading: Double?
    let bearing: Double?
    let aligned: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private typealias P = WaqarHorizonPalette

    /// The live tolerance: within ±5° the phone counts as aligned, so the top zone is drawn that wide.
    private static let toleranceDegrees: Double = 5

    private var hasBearing: Bool { bearing != nil }
    /// Where the Kaaba sits on the rim: its live angle from the top of the phone, or — without a
    /// heading — its bearing from north, with north drawn at the top.
    private var kaabaAngle: Double {
        if let deviation { return min(max(deviation, -180), 180) }
        return WaqarQiblaBearing.shortestAngle(between: bearing ?? 0, and: 0)
    }

    var body: some View {
        GeometryReader { geometry in
            let s = min(geometry.size.width, geometry.size.height)
            ZStack {
                Circle()
                    .fill(P.card)
                    .padding(s * 0.065)
                    .shadow(color: WaqarHorizonPalette.shadow.opacity(0.14), radius: 12, y: 6)
                dial(s: s)
                if let heading {
                    letters(s: s)
                        .rotationEffect(.degrees(-heading))
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: heading)
                }
                if hasBearing {
                    marker(s: s)
                        .rotationEffect(.degrees(kaabaAngle))
                        .opacity(deviation == nil ? 0.45 : 1)
                        .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.72), value: deviation)
                }
                centre(s: s)
            }
            .frame(width: s, height: s)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        // Geometry only, like the Kaaba cube: never mirrored by the RTL layout.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("بوصلة اتجاه القبلة"))
        .accessibilityValue(!hasBearing ? tr("الاتجاه غير متاح قبل تحديد الموقع") :
            deviation == nil ? tr("تم حساب الاتجاه، في انتظار قراءة الشمال الحقيقي") :
            aligned ? tr("الهاتف بمحاذاة القبلة تقريبًا") : tr("استدر حتى تصل الكعبة إلى أعلى الحلقة"))
    }

    /// Rim, fine degree ticks, the target zone at the top and the notch above it.
    private func dial(s: CGFloat) -> some View {
        Canvas { context, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let lw = s * 0.045
            let r = (s - lw) / 2 - s * 0.02
            func point(_ radius: CGFloat, _ degrees: Double) -> CGPoint {
                let a = degrees * .pi / 180
                return CGPoint(x: c.x + radius * CGFloat(sin(a)), y: c.y - radius * CGFloat(cos(a)))
            }
            let ringRect = CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
            context.stroke(Path(ellipseIn: ringRect), with: .color(aligned ? P.accent : P.track), lineWidth: lw)
            // Degree ticks every 6°, longer every 30°.
            let tickTop = r - lw * 0.5 - s * 0.012
            for i in 0..<60 {
                let major = i % 5 == 0
                let len = major ? s * 0.032 : s * 0.018
                var path = Path()
                path.move(to: point(tickTop, Double(i) * 6))
                path.addLine(to: point(tickTop - len, Double(i) * 6))
                context.stroke(path, with: .color(P.muted.opacity(major ? 0.5 : 0.25)),
                               lineWidth: major ? 1.6 : 1)
            }
            // Target zone at twelve o'clock (±tolerance): where the Kaaba should land.
            var zone = Path()
            zone.addArc(center: c, radius: r,
                        startAngle: .degrees(-90 - Self.toleranceDegrees * 2),
                        endAngle: .degrees(-90 + Self.toleranceDegrees * 2), clockwise: false)
            context.stroke(zone, with: .color(Color(hex: 0x3F8A63)),
                           style: StrokeStyle(lineWidth: lw, lineCap: .round))
            // Notch: the top of the phone.
            var notch = Path()
            notch.move(to: point(r + lw * 0.5 + s * 0.02, -4))
            notch.addLine(to: point(r + lw * 0.5 + s * 0.02, 4))
            notch.addLine(to: point(r - lw * 0.2, 0))
            notch.closeSubpath()
            context.fill(notch, with: .color(Color(hex: 0x254D32)))
        }
    }

    /// ش ق ج غ around the dial; north in the alert colour. Shown only with a live heading.
    private func letters(s: CGFloat) -> some View {
        ZStack {
            ForEach(Array([tr("ش|جهة"), tr("ق|جهة"), tr("ج|جهة"), tr("غ|جهة")].enumerated()), id: \.offset) { index, letter in
                Text(letter)
                    .font(.system(size: s * 0.05, weight: .bold))
                    .foregroundStyle(index == 0 ? Color(hex: 0xB5451F) : P.muted)
                    .offset(y: -s * 0.31)
                    .rotationEffect(.degrees(Double(index) * 90))
            }
        }
        .frame(width: s, height: s)
    }

    /// The Kaaba on the rim with a soft gold beam from the centre towards it (drawn pointing up).
    private func marker(s: CGFloat) -> some View {
        ZStack {
            Capsule()
                .fill(LinearGradient(colors: [P.gold.opacity(0), P.gold], startPoint: .bottom, endPoint: .top))
                .frame(width: s * 0.018, height: s * 0.17)
                .offset(y: -s * 0.29)
            WaqarKaabaCube()
                .frame(width: s * 0.12, height: s * 0.15)
                .offset(y: -s * 0.435)
                .shadow(color: WaqarHorizonPalette.shadow.opacity(0.3), radius: 3, y: 2)
        }
        .frame(width: s, height: s)
    }

    /// How far to turn, large; a check when aligned; the bearing from north without a heading.
    @ViewBuilder private func centre(s: CGFloat) -> some View {
        VStack(spacing: 0) {
            if aligned {
                Image(systemName: "checkmark")
                    .font(.system(size: s * 0.16, weight: .bold))
                    .foregroundStyle(P.accent)
            } else if let deviation {
                Text(verbatim: "\(Int(abs(deviation).rounded()))°")
                    .font(WaqarBrandFont.time(size: s * 0.19, relativeTo: .largeTitle, weight: .medium,
                                              fallback: .system(size: s * 0.19, weight: .medium).monospacedDigit()))
                    .foregroundStyle(P.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(deviation > 0 ? tr("إلى يمينك") : tr("إلى يسارك"))
                    .font(.system(size: s * 0.045, weight: .medium))
                    .foregroundStyle(P.muted)
            } else if let bearing {
                Text(verbatim: "\(Int(bearing.rounded()))°")
                    .font(WaqarBrandFont.time(size: s * 0.17, relativeTo: .largeTitle, weight: .medium,
                                              fallback: .system(size: s * 0.17, weight: .medium).monospacedDigit()))
                    .foregroundStyle(P.muted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(tr("من الشمال"))
                    .font(.system(size: s * 0.045, weight: .medium))
                    .foregroundStyle(P.muted)
            } else {
                Text(verbatim: "—")
                    .font(.system(size: s * 0.16, weight: .medium))
                    .foregroundStyle(P.muted)
            }
        }
        .frame(width: s * 0.5)
        // Text reads right-to-left again inside the left-to-right dial.
        .environment(\.layoutDirection, .waqar)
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
