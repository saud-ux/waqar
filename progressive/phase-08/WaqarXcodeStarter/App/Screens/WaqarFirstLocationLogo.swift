import SwiftUI
import WaqarWords

/// D252 (replacing D237's map): the first time the app finds the user's place, Home's photo gives way to
/// an ivory ground on which the Waqar logo draws itself, the outer arch and then the inner one. While the
/// search goes on the finished arches breathe. When the place comes, the sand base line appears, the gold
/// pin drops inside the inner arch, the words say «وجدنا موقعك» and then the place, and the whole ground fades
/// to show Home underneath. Shown once; travelling never shows it.
struct WaqarFirstLocationLogo: View {
    let moment: WaqarFirstLocationMoment
    /// The box the logo and its words are centred in, from the top of this view.
    let areaTop: CGFloat
    let areaHeight: CGFloat
    let onEnd: () -> Void

    private static let ivory = Color(hex: 0xF8F6EF)
    private static let forest = Color(hex: 0x234F40)
    private static let sage = Color(hex: 0x748D7B)
    private static let sand = Color(hex: 0xD7C49E)
    private static let gold = Color(hex: 0xC9A24D)
    /// Light or dark, the ground is ivory, so the second line keeps its light-mode ink.
    private static let muted = Color(hex: 0x6B6459)
    private static let gap: CGFloat = 12
    private static let labelHeight: CGFloat = 38

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let scene = WaqarFirstLocationScene(moment: moment, now: timeline.date)
                ZStack(alignment: .top) {
                    Self.ivory
                    VStack(spacing: Self.gap) {
                        logo(scene, width: logoWidth(in: geo.size))
                        label(scene)
                            .frame(height: Self.labelHeight, alignment: .top)
                    }
                    .frame(width: geo.size.width, height: areaHeight)
                    .padding(.top, areaTop)
                }
                .opacity(scene.opacity)
            }
        }
        // The logo is never mirrored; the words keep the language's own direction below.
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: moment) {
            guard let end = WaqarFirstLocationScene.end(of: moment) else { return }
            let wait = end.timeIntervalSinceNow
            if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
            guard !Task.isCancelled else { return }
            onEnd()
        }
    }

    /// The logo's full 1024 square would be 57% of the width; only the part with the drawing is laid out.
    private func logoWidth(in size: CGSize) -> CGFloat {
        let room = max(areaHeight - Self.gap - Self.labelHeight, 1)
        let square = min(size.width * 0.57, room * 1024 / WaqarLogoPart.box.height)
        return max(square, 1) * WaqarLogoPart.box.width / 1024
    }

    private func logo(_ scene: WaqarFirstLocationScene, width: CGFloat) -> some View {
        // Points per unit of the logo's 1024 square.
        let k = width / WaqarLogoPart.box.width
        return ZStack {
            WaqarLogoPart.outer
                .trim(from: 0, to: CGFloat(scene.outerTrim))
                .stroke(Self.forest, style: StrokeStyle(lineWidth: 40 * k, lineCap: .round, lineJoin: .round))
                .opacity(scene.outerTrim > 0 ? scene.archOpacity : 0)
            WaqarLogoPart.inner
                .trim(from: 0, to: CGFloat(scene.innerTrim))
                .stroke(Self.sage, style: StrokeStyle(lineWidth: 31 * k, lineCap: .round, lineJoin: .round))
                .opacity(scene.innerTrim > 0 ? scene.archOpacity : 0)
            WaqarLogoPart.base
                .stroke(Self.sand, style: StrokeStyle(lineWidth: 17 * k, lineCap: .round, lineJoin: .round))
                .opacity(0.9 * scene.baseOpacity)
            ZStack {
                WaqarLogoPart.pin.fill(Self.gold)
                WaqarLogoPart.pinDot.fill(Self.ivory)
            }
            .offset(y: CGFloat(scene.pinLift) * k)
            .opacity(scene.pinOpacity)
        }
        .frame(width: width, height: WaqarLogoPart.box.height * k)
    }

    /// «نحدد موقعك…», then «وجدنا موقعك», then the place: each new line rises into the place of the last.
    private func label(_ scene: WaqarFirstLocationScene) -> some View {
        let step = scene.labelStep
        return ZStack(alignment: .top) {
            VStack(spacing: 2) {
                Text(step == 0 ? tr("نحدد موقعك…") : step == 1 ? tr("وجدنا موقعك") : scene.placeName)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Self.forest)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if step == 2 {
                    Text(tr("حسب موقعك الآن"))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Self.muted)
                        .lineLimit(1)
                }
            }
            .id(step)
            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 10)),
                                    removal: .opacity.combined(with: .offset(y: -10))))
        }
        .padding(.horizontal, 16)
        .animation(.easeOut(duration: 0.45), value: step)
        .environment(\.layoutDirection, .waqar)
    }
}

/// The approved logo's lines (branding/Waqar_C_Light_APPROVED.svg, a 1024 square) and the pin that
/// lands inside the inner arch, in the same units. Only `box`, the part of the square that holds the
/// drawing with its round stroke ends, is laid out.
enum WaqarLogoPart: Shape {
    case outer, inner, base, pin, pinDot

    static let box = CGRect(x: 198, y: 145, width: 628, height: 704)

    func path(in rect: CGRect) -> Path {
        let k = min(rect.width / Self.box.width, rect.height / Self.box.height)
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + (x - Self.box.minX) * k, y: rect.minY + (y - Self.box.minY) * k)
        }
        var path = Path()
        switch self {
        case .outer:
            path.move(to: at(218, 812))
            path.addLine(to: at(218, 520))
            path.addQuadCurve(to: at(512, 165), control: at(218, 336))
            path.addQuadCurve(to: at(806, 520), control: at(806, 336))
            path.addLine(to: at(806, 812))
        case .inner:
            path.move(to: at(327, 813))
            path.addLine(to: at(327, 558))
            path.addQuadCurve(to: at(512, 328), control: at(327, 433))
            path.addQuadCurve(to: at(697, 558), control: at(697, 433))
            path.addLine(to: at(697, 813))
        case .base:
            path.move(to: at(300, 840))
            path.addQuadCurve(to: at(723, 840), control: at(512, 810))
        case .pin:
            path.move(to: at(512, 670))
            path.addCurve(to: at(450, 552), control1: at(466, 610), control2: at(450, 582))
            // Over the top of the head, from its left side to its right.
            path.addArc(center: at(512, 552), radius: 62 * k,
                        startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            path.addCurve(to: at(512, 670), control1: at(574, 582), control2: at(558, 610))
            path.closeSubpath()
        case .pinDot:
            let middle = at(512, 552)
            path.addEllipse(in: CGRect(x: middle.x - 24 * k, y: middle.y - 24 * k, width: 48 * k, height: 48 * k))
        }
        return path
    }
}

/// One moment of the first-location logo.
struct WaqarFirstLocationScene {
    /// The outer arch draws for this long from the start; the inner one starts later and ends at `drawn`.
    static let outerFor = 2.4
    static let innerAt = 0.8, innerFor = 2.2
    /// Both arches are whole; a place that came sooner waits for this.
    static let drawn = 3.0
    /// Still searching after that: the arches breathe between 0.75 and 1, once every this many seconds.
    static let breath = 3.2
    /// After the place is known (and the arches are whole): the arches come back to full in `steadyFor`,
    /// the base line fades in, the pin drops, «وجدنا موقعك» gives way to the place, the ground fades, the end.
    static let steadyFor = 0.4
    static let baseFor = 0.5
    static let dropAt = 0.3, dropFor = 0.6
    static let nameAt = 1.5
    static let fadeAt = 2.8, fadeFor = 0.6
    /// The pin falls from this far above its place, in the logo's units.
    static let dropHeight = 90.0

    /// Seconds since the search began.
    let elapsed: Double
    /// Seconds from the beginning to when the found part starts; nil while still looking.
    private let foundStart: Double?
    let placeName: String

    init(moment: WaqarFirstLocationMoment, now: Date) {
        switch moment {
        case .scanning(let since):
            elapsed = max(0, now.timeIntervalSince(since))
            foundStart = nil
            placeName = ""
        case .found(let since, let at, _, _, let name):
            elapsed = max(0, now.timeIntervalSince(since))
            foundStart = max(at.timeIntervalSince(since), Self.drawn)
            placeName = name
        }
    }

    /// When Home has the screen back.
    static func end(of moment: WaqarFirstLocationMoment) -> Date? {
        guard case .found(let since, let at, _, _, _) = moment else { return nil }
        return since.addingTimeInterval(max(at.timeIntervalSince(since), drawn) + fadeAt + fadeFor)
    }

    private static func clamp(_ value: Double) -> Double { min(1, max(0, value)) }
    private static func curve(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> UnitCurve {
        .bezier(startControlPoint: UnitPoint(x: a, y: b), endControlPoint: UnitPoint(x: c, y: d))
    }
    private static let easeInOut = curve(0.42, 0, 0.58, 1)
    private static let easeOut = curve(0, 0, 0.58, 1)
    /// Goes a little past its end and comes back: the pin's one small bounce.
    private static let drop = curve(0.3, 1.7, 0.5, 1)

    /// Seconds since the found part started; negative before.
    private var afterFound: Double { foundStart.map { elapsed - $0 } ?? -1 }

    var outerTrim: Double { Self.easeInOut.value(at: Self.clamp(elapsed / Self.outerFor)) }
    var innerTrim: Double { Self.easeInOut.value(at: Self.clamp((elapsed - Self.innerAt) / Self.innerFor)) }

    private static func breathing(at time: Double) -> Double {
        guard time > drawn else { return 1 }
        return 0.875 + 0.125 * cos(2 * Double.pi * (time - drawn) / breath)
    }

    /// Full while drawing, breathing while the search goes on, steady again once the place is known.
    var archOpacity: Double {
        guard let start = foundStart else { return Self.breathing(at: elapsed) }
        guard elapsed > start else { return Self.breathing(at: elapsed) }
        let from = Self.breathing(at: start)
        return from + (1 - from) * Self.clamp((elapsed - start) / Self.steadyFor)
    }

    var baseOpacity: Double { Self.easeOut.value(at: Self.clamp(afterFound / Self.baseFor)) }

    var pinOpacity: Double { Self.clamp((afterFound - Self.dropAt) / 0.2) }

    /// How far above its place the pin is, in the logo's units (negative is up).
    var pinLift: Double {
        -Self.dropHeight * (1 - Self.drop.value(at: Self.clamp((afterFound - Self.dropAt) / Self.dropFor)))
    }

    /// 0 «نحدد موقعك…», 1 «وجدنا موقعك», 2 the place.
    var labelStep: Int {
        let after = afterFound
        return after < 0 ? 0 : after < Self.nameAt ? 1 : 2
    }

    /// The whole ground, fading at the end.
    var opacity: Double {
        1 - Self.easeInOut.value(at: Self.clamp((afterFound - Self.fadeAt) / Self.fadeFor))
    }
}

/// The small radar beside the city name while the place is being found (D237), and on «موقعي الحالي».
struct WaqarRadarGlyph: View {
    var body: some View {
        Canvas { context, size in
            let k = min(size.width, size.height) / 20
            let gold = Color(hex: 0xB5873F)
            context.stroke(Path(ellipseIn: CGRect(x: 1.8 * k, y: 1.8 * k, width: 16.4 * k, height: 16.4 * k)),
                           with: .color(gold), lineWidth: 1.3 * k)
            context.stroke(Path(ellipseIn: CGRect(x: 6 * k, y: 6 * k, width: 8 * k, height: 8 * k)),
                           with: .color(gold.opacity(0.5)), lineWidth: 0.8 * k)
            var beam = context
            beam.translateBy(x: 10 * k, y: 10 * k)
            beam.rotate(by: .degrees(40))
            var wedge = Path()
            wedge.move(to: .zero)
            for step in 0...6 {
                let radians = (-90.0 + Double(step) * 10) * .pi / 180
                wedge.addLine(to: CGPoint(x: 8.2 * k * CGFloat(cos(radians)), y: 8.2 * k * CGFloat(sin(radians))))
            }
            wedge.closeSubpath()
            beam.fill(wedge, with: .color(Color(hex: 0xD9B56E).opacity(0.65)))
            var line = Path()
            line.move(to: .zero)
            line.addLine(to: CGPoint(x: 0, y: -8.2 * k))
            beam.stroke(line, with: .color(gold), lineWidth: 1.2 * k)
            context.fill(Path(ellipseIn: CGRect(x: 8.4 * k, y: 8.4 * k, width: 3.2 * k, height: 3.2 * k)),
                         with: .color(Color(hex: 0x254D32)))
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}
