import SwiftUI
import CoreLocation
import WaqarPrayerCore
import WaqarPresentationCore

/// WAQAR's approved Qibla design (visual reference: the owner's selected third concept).
/// The scenery is drawn locally; no third-party image or network dependency is needed.
/// A direction is never invented: the numeric bearing requires a resolved place, while
/// live alignment requires an accurate true-north reading from the device.
struct QiblaScreen: View {
    @EnvironmentObject private var session: WaqarSession
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var compass = WaqarQiblaHeadingProvider()

    private let mint = Color(red: 0.62, green: 0.81, blue: 0.68)
    private let cream = Color(red: 0.98, green: 0.96, blue: 0.89)

    private var bearing: Double? {
        guard let place = session.place else { return nil }
        return WaqarQiblaBearing.bearing(latitude: place.latitude, longitude: place.longitude)
    }

    private var accurateHeading: Double? {
        compass.headingAccuracy >= 0 && compass.headingAccuracy <= 20
            ? compass.trueHeading : nil
    }

    private var deviation: Double? {
        guard let bearing, let heading = accurateHeading else { return nil }
        return WaqarQiblaBearing.shortestAngle(between: bearing, and: heading)
    }

    private var aligned: Bool { deviation.map { abs($0) <= 5 } ?? false }

    private var statusTitle: String {
        guard bearing != nil else { return "حدّد موقعك لتحديد القبلة" }
        if aligned { return "أنت الآن باتجاه القبلة" }
        if accurateHeading == nil { return "تم حساب اتجاه القبلة" }
        return "حرّك هاتفك باتجاه علامة الكعبة"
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
        return "وجّه أعلى الهاتف نحو علامة الكعبة حتى تستقيم مع المؤشر."
    }

    var body: some View {
        GeometryReader { screen in
            ScrollView {
                VStack(spacing: 0) {
                    header
                        .padding(.top, 8)

                    Spacer(minLength: 32)

                    VStack(spacing: 10) {
                        HStack(spacing: 9) {
                            Image(systemName: aligned ? "checkmark.circle.fill" : "location.north.circle")
                                .foregroundStyle(mint)
                                .symbolEffect(.pulse, options: .repeating, isActive: aligned && !reduceMotion)
                            Text(statusTitle)
                                .font(.title3.weight(.bold))
                                .multilineTextAlignment(.center)
                                .accessibilityIdentifier("qibla.status")
                        }
                        .foregroundStyle(cream)

                        Label(session.city ?? "الموقع غير محدد", systemImage: "location.fill")
                            .font(.subheadline)
                            .foregroundStyle(cream.opacity(0.67))
                            .accessibilityIdentifier("qibla.city")
                    }
                    .padding(.horizontal, 9)

                    Spacer(minLength: 25)

                    WaqarQiblaDial(bearing: bearing, deviceHeading: accurateHeading, aligned: aligned)
                        .frame(maxWidth: 390)
                        .padding(.horizontal, 5)
                        .accessibilityIdentifier("qibla.compass")

                    VStack(spacing: 9) {
                        WaqarMihrabFlourish()
                            .frame(width: 120, height: 23)
                            .foregroundStyle(mint.opacity(0.85))
                            .accessibilityHidden(true)
                        if let bearing {
                            Text(WaqarArabic.digits(Int(bearing.rounded())) + "°")
                                .font(.system(size: 58, weight: .semibold, design: .serif))
                                .monospacedDigit()
                                .foregroundStyle(cream)
                                .accessibilityIdentifier("qibla.bearing")
                                .accessibilityLabel("زاوية اتجاه القبلة")
                                .accessibilityValue("\(Int(bearing.rounded())) درجة من الشمال الحقيقي")
                        } else {
                            Text("—°")
                                .font(.system(size: 58, weight: .semibold, design: .serif))
                                .foregroundStyle(cream.opacity(0.7))
                                .accessibilityIdentifier("qibla.bearingUnavailable")
                        }
                        Text("اتجاه القبلة من موقعك باتجاه الشمال الحقيقي")
                            .font(.caption)
                            .foregroundStyle(cream.opacity(0.65))
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 28)

                    Spacer(minLength: 22)

                    Text(statusExplanation)
                        .font(.caption)
                        .foregroundStyle(cream.opacity(0.76))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 18)
                        .accessibilityIdentifier("qibla.guidance")

                    if session.place == nil {
                        NavigationLink {
                            CityPickerView()
                        } label: {
                            Label("اختيار المدينة", systemImage: "location")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                                .background(cream.opacity(0.12), in: Capsule())
                                .overlay(Capsule().stroke(cream.opacity(0.45)))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(cream)
                        .padding(.top, 14)
                        .accessibilityIdentifier("qibla.chooseCity")
                    }

                    Spacer(minLength: 28)
                }
                .padding(.horizontal, 17)
                .frame(minHeight: screen.size.height)
            }
            .scrollIndicators(.hidden)
            .background { WaqarQiblaNightscape().ignoresSafeArea() }
        }
        .toolbar(.hidden, for: .navigationBar)
        .preferredColorScheme(.dark)
        .onAppear { compass.start() }
        .onDisappear { compass.stop() }
    }

    private var header: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.right")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(cream)
                    .frame(width: 44, height: 44)
                    .background(cream.opacity(0.1), in: Circle())
                    .overlay(Circle().stroke(cream.opacity(0.15)))
            }
            .accessibilityLabel("رجوع")
            Spacer(minLength: 0)
            Text("القبلة")
                .font(.title2.weight(.bold))
                .foregroundStyle(cream)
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

/// Light ivory dial text and a custom Kaaba marker; no copied icon assets.
private struct WaqarQiblaDial: View {
    let bearing: Double?
    let deviceHeading: Double?
    let aligned: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let ring = Color(red: 0.64, green: 0.82, blue: 0.69)
    private let ivory = Color(red: 0.96, green: 0.96, blue: 0.90)

    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            let r = size / 2
            let heading = deviceHeading ?? 0
            let offset = bearing.map { WaqarQiblaBearing.shortestAngle(between: $0, and: heading) } ?? 0

            ZStack {
                Circle()
                    .fill(Color(red: 0.08, green: 0.20, blue: 0.16).opacity(0.28))
                Circle()
                    .stroke(ring.opacity(aligned ? 0.9 : 0.5), lineWidth: aligned ? 3 : 2)
                    .padding(3)
                    .shadow(color: ring.opacity(aligned ? 0.45 : 0.13), radius: aligned ? 14 : 9)
                Circle().stroke(ring.opacity(0.08), lineWidth: 11).padding(13)
                Circle().stroke(ring.opacity(0.17), lineWidth: 1).padding(25)

                ForEach(0..<72, id: \.self) { tick in
                    Capsule()
                        .fill(ivory.opacity(tick.isMultiple(of: 9) ? 0.57 : 0.24))
                        .frame(width: tick.isMultiple(of: 9) ? 2 : 1,
                               height: tick.isMultiple(of: 9) ? 11 : 5)
                        .offset(y: -r * 0.88)
                        .rotationEffect(.degrees(Double(tick) * 5 - heading))
                }

                cardinal("شمال", degrees: 0, heading: heading, radius: r)
                cardinal("شرق", degrees: 90, heading: heading, radius: r)
                cardinal("جنوب", degrees: 180, heading: heading, radius: r)
                cardinal("غرب", degrees: 270, heading: heading, radius: r)

                if bearing != nil {
                    VStack(spacing: 0) {
                        WaqarKaabaMark()
                            .frame(width: 48, height: 50)
                        RoundedRectangle(cornerRadius: 2)
                            .fill(ring)
                            .frame(width: 3.5, height: r * 0.45)
                    }
                    .offset(y: -r * 0.23)
                    .rotationEffect(.degrees(offset))
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.38), value: offset)
                    .accessibilityHidden(true)
                }

                Circle()
                    .fill(Color(red: 0.11, green: 0.27, blue: 0.21))
                    .frame(width: 48, height: 48)
                    .overlay(Circle().stroke(ivory.opacity(0.12)))
                Circle().fill(ring).frame(width: 13, height: 13)

                Image(systemName: "triangle.fill")
                    .font(.system(size: 15))
                    .rotationEffect(.degrees(180))
                    .foregroundStyle(ring)
                    .offset(y: -r + 17)
                    .accessibilityHidden(true)
            }
            .frame(width: size, height: size)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
        }
        // A compass is geometry, not reading order. In the app's RTL layout SwiftUI mirrors x positions,
        // which drew the dial as a mirror image (clockwise جنوب→شرق→شمال→غرب on device, 2026-11-02 screenshots)
        // and placed the Kaaba mark on the wrong side, so the turn direction was reversed.
        .environment(\.layoutDirection, .leftToRight)
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("بوصلة اتجاه القبلة")
        .accessibilityValue(bearing == nil ? "الاتجاه غير متاح قبل تحديد الموقع" :
            deviceHeading == nil ? "تم حساب الاتجاه، في انتظار قراءة الشمال الحقيقي" :
            aligned ? "الهاتف بمحاذاة القبلة تقريبًا" : "حرّك الجهاز باتجاه علامة الكعبة")
    }

    private func cardinal(_ name: String, degrees: Double, heading: Double, radius: CGFloat) -> some View {
        let angle = (degrees - heading) * .pi / 180
        return Text(name)
            .font(.caption.weight(.medium))
            .foregroundStyle(ivory.opacity(0.79))
            .position(x: radius + CGFloat(sin(angle)) * radius * 0.66,
                      y: radius - CGFloat(cos(angle)) * radius * 0.66)
    }
}

private struct WaqarKaabaMark: View {
    var body: some View {
        ZStack {
            UnevenRoundedRectangle(topLeadingRadius: 9, topTrailingRadius: 9)
                .fill(Color(red: 0.07, green: 0.12, blue: 0.12))
                .overlay {
                    UnevenRoundedRectangle(topLeadingRadius: 9, topTrailingRadius: 9)
                        .stroke(Color(red: 0.77, green: 0.72, blue: 0.56).opacity(0.6))
                }
            Rectangle()
                .fill(Color(red: 0.79, green: 0.67, blue: 0.43))
                .frame(height: 6)
                .offset(y: -11)
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(red: 0.83, green: 0.73, blue: 0.52))
                .frame(width: 9, height: 16)
                .offset(y: 12)
        }
        .rotationEffect(.degrees(-4))
    }
}

private struct WaqarMihrabFlourish: View {
    var body: some View {
        GeometryReader { geo in
            Path { path in
                let mid = geo.size.width / 2
                let y = geo.size.height * 0.72
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: mid - 18, y: y))
                path.addQuadCurve(to: CGPoint(x: mid, y: 2), control: CGPoint(x: mid - 13, y: 5))
                path.addQuadCurve(to: CGPoint(x: mid + 18, y: y), control: CGPoint(x: mid + 13, y: 5))
                path.addLine(to: CGPoint(x: geo.size.width, y: y))
            }
            .stroke(style: StrokeStyle(lineWidth: 1.25, lineCap: .round))
        }
    }
}

/// WAQAR's original illustrated nightscape: mosque, horizon and crescent,
/// drawn using SwiftUI so no image copyright or network resource is involved.
private struct WaqarQiblaNightscape: View {
    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.07, green: 0.16, blue: 0.15),
                        Color(red: 0.08, green: 0.20, blue: 0.17),
                        Color(red: 0.06, green: 0.16, blue: 0.13)
                    ],
                    startPoint: .top, endPoint: .bottom
                )

                Circle()
                    .fill(Color(red: 0.66, green: 0.74, blue: 0.59).opacity(0.14))
                    .frame(width: width * 0.8, height: width * 0.8)
                    .blur(radius: 70)
                    .position(x: width * 0.56, y: height * 0.20)

                Path { path in
                    path.move(to: CGPoint(x: 0, y: height * 0.23))
                    path.addQuadCurve(to: CGPoint(x: width * 0.5, y: height * 0.22),
                                      control: CGPoint(x: width * 0.26, y: height * 0.15))
                    path.addQuadCurve(to: CGPoint(x: width, y: height * 0.21),
                                      control: CGPoint(x: width * 0.75, y: height * 0.16))
                    path.addLine(to: CGPoint(x: width, y: height * 0.34))
                    path.addLine(to: CGPoint(x: 0, y: height * 0.34))
                    path.closeSubpath()
                }
                .fill(Color(red: 0.12, green: 0.25, blue: 0.21).opacity(0.72))

                WaqarMosqueSilhouette(
                    minaretHeights: [height * 0.06, height * 0.10],
                    trailingMinaretHeights: [height * 0.09, height * 0.065],
                    domeWidth: width * 0.16,
                    domeHeight: height * 0.08,
                    spacing: width * 0.02
                )
                .foregroundStyle(Color(red: 0.09, green: 0.20, blue: 0.17))
                .frame(width: width * 0.58, height: height * 0.12, alignment: .bottom)
                .position(x: width * 0.58, y: height * 0.23)

                Image(systemName: "moon.fill")
                    .font(.system(size: 20, weight: .ultraLight))
                    .foregroundStyle(Color(red: 0.85, green: 0.79, blue: 0.62).opacity(0.82))
                    .position(x: width * 0.22, y: height * 0.14)
                    .accessibilityHidden(true)

                LinearGradient(
                    colors: [.clear, Color(red: 0.06, green: 0.17, blue: 0.14).opacity(0.46),
                             Color(red: 0.06, green: 0.17, blue: 0.14)],
                    startPoint: .top, endPoint: .bottom
                )
            }
            .frame(width: width, height: height)
        }
        .accessibilityHidden(true)
    }
}
