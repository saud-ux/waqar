import SwiftUI
import CoreLocation
import WaqarPrayerCore
import WaqarPresentationCore

/// Qibla «المحراب» (owner choice 2026-11-02, round 2 design «و»; mockup in
/// docs/design-proposals/2026-11-02-quran-qibla/): a golden prayer niche frames the direction and the
/// Kaaba slides into it as the phone turns; aligned, the niche fills green and the phone taps once.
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
        return "أمسك الهاتف مستويًا ثم استدر حتى تستقر الكعبة في وسط المحراب."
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

                WaqarQiblaMihrab(deviation: deviation, hasBearing: bearing != nil, aligned: aligned)
                    .frame(maxWidth: 320)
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

    private var header: some View {
        HStack {
            if showsBack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.right")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(P.accent)
                        .frame(width: 44, height: 44)
                        .background(P.card, in: Circle())
                }
                .accessibilityLabel("رجوع")
            } else {
                Color.clear.frame(width: 44, height: 44).accessibilityHidden(true)
            }
            Spacer(minLength: 0)
            Text("القبلة")
                .font(.title2.weight(.bold))
                .foregroundStyle(P.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("qibla.title")
            Spacer(minLength: 0)
            Color.clear.frame(width: 44, height: 44)
        }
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

/// The prayer niche. Laid out left-to-right on purpose: it is geometry, and in the app's RTL layout
/// SwiftUI would mirror the horizontal offset (the bug that mirrored the old compass dial).
private struct WaqarQiblaMihrab: View {
    let deviation: Double?
    let hasBearing: Bool
    let aligned: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private typealias P = WaqarHorizonPalette

    var body: some View {
        GeometryReader { geometry in
            let w = geometry.size.width, h = geometry.size.height
            // ±60° spans the width; further turns pin the Kaaba to the edge on its side.
            let shift = CGFloat(max(-60, min(60, deviation ?? 0)) / 60) * (w / 2 - 34)
            ZStack {
                WaqarMihrabArch(inset: 0)
                    .fill(aligned ? P.accent : P.card)
                WaqarMihrabArch(inset: 0)
                    .stroke(P.gold, lineWidth: 2.5)
                WaqarMihrabArch(inset: 16)
                    .stroke(P.gold.opacity(0.45), lineWidth: 1)
                Path { path in
                    path.move(to: CGPoint(x: w / 2, y: h * 0.2))
                    path.addLine(to: CGPoint(x: w / 2, y: h * 0.9))
                }
                .stroke(aligned ? Color(hex: 0xFFE3A3) : P.gold, style: StrokeStyle(lineWidth: 1.5, dash: [3, 6]))
                Rectangle()
                    .fill(P.gold)
                    .frame(height: 2)
                    .position(x: w / 2, y: h - 1)
                if hasBearing {
                    ZStack {
                        if aligned {
                            Circle().fill(Color(hex: 0xFFD98A).opacity(0.35)).frame(width: 104, height: 104)
                            Circle().fill(Color(hex: 0xFFD98A).opacity(0.35)).frame(width: 72, height: 72)
                        }
                        WaqarKaabaCube().frame(width: 56, height: 72)
                    }
                    .opacity(deviation == nil ? 0.45 : 1)
                    .position(x: w / 2 + shift, y: h * 0.52)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.3), value: shift)
                }
            }
        }
        .aspectRatio(300 / 290, contentMode: .fit)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("محراب اتجاه القبلة")
        .accessibilityValue(!hasBearing ? "الاتجاه غير متاح قبل تحديد الموقع" :
            deviation == nil ? "تم حساب الاتجاه، في انتظار قراءة الشمال الحقيقي" :
            aligned ? "الهاتف بمحاذاة القبلة تقريبًا" : "استدر حتى تستقر الكعبة في وسط المحراب")
    }
}

/// Pointed arch standing on the bottom edge; `inset` draws the inner line.
private struct WaqarMihrabArch: Shape {
    let inset: CGFloat

    func path(in rect: CGRect) -> Path {
        let mid = rect.midX
        let half = rect.width * 0.26 - inset
        let bottom = rect.maxY
        let shoulder = rect.minY + rect.height * 0.36 + inset * 0.3
        let apex = rect.minY + rect.height * 0.06 + inset * 1.2
        var path = Path()
        path.move(to: CGPoint(x: mid - half, y: bottom))
        path.addLine(to: CGPoint(x: mid - half, y: shoulder))
        path.addQuadCurve(to: CGPoint(x: mid, y: apex), control: CGPoint(x: mid - half, y: apex + rect.height * 0.08))
        path.addQuadCurve(to: CGPoint(x: mid + half, y: shoulder), control: CGPoint(x: mid + half, y: apex + rect.height * 0.08))
        path.addLine(to: CGPoint(x: mid + half, y: bottom))
        return path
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
