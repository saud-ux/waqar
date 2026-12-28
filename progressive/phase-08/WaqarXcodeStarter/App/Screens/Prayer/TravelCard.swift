import SwiftUI
import WaqarPresentationCore

/// The card that is a sky (D222). Off, the plane waits on its runway in the sand; on, it takes off and
/// stays up among the clouds. Off again, it flies out of the card and comes in to land behind the words.
struct TravelCard: View {
    let on: Bool
    let night: Bool
    let title: String
    let onDetail: String
    let offDetail: String
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// When the switch last moved. Nil until then: the page opens with the plane already in its place.
    @State private var changed: Date?
    /// The sky stops drawing again once a landed plane stands still.
    @State private var resting = true

    private static let height: CGFloat = 96

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline.weight(.bold))
                    .foregroundStyle(on ? Color(hex: 0x12384F) : WaqarLocationSky.ink(night: night))
                ZStack(alignment: .leading) {   // the old and new words share one place while they change
                    Text(on ? onDetail : offDetail).font(.footnote)
                        .foregroundStyle(on ? Color(hex: 0x12384F) : WaqarLocationSky.muted(night: night))
                        .id(on)
                        .transition(.opacity)
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: Self.height - 28, alignment: .leading)
            .padding(.leading, 14)
            .padding(.trailing, 118)   // the plane's own side stays free of words
            .padding(.vertical, 14)
            .background { scene }
            .clipShape(RoundedRectangle(cornerRadius: WaqarLook.corner(20), style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: WaqarLook.corner(20), style: .continuous))
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.4), value: on)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .onChange(of: on) { changed = Date() }
        .task(id: on) {
            resting = false
            guard !on else { return }
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { resting = true }
        }
    }

    private var scene: some View {
        TimelineView(.animation(paused: reduceMotion || resting)) { timeline in
            let passed = reduceMotion ? nil : changed.map { max(0, timeline.date.timeIntervalSince($0)) }
            Canvas { context, size in
                let drawing = TravelScene(on: on, night: night, passed: passed ?? .infinity,
                                          bobbing: reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate)
                drawing.draw(in: context, size: size)
            }
        }
        // The scene is drawn with the words on its right; in English they are on the left.
        .environment(\.layoutDirection, .leftToRight)
        .scaleEffect(x: LayoutDirection.waqar == .rightToLeft ? 1 : -1)
        .accessibilityHidden(true)
    }
}

/// One moment of the card's scene. The same numbers as `TravelCard.kt`.
private struct TravelScene {
    let on: Bool
    let night: Bool
    /// Seconds since the switch moved.
    let passed: Double
    let bobbing: Double

    private struct Pose { var x = 0.0, y = 0.0, turn = 0.0 }
    /// `easing` leads from this stop to the next; nil stays here until then.
    private struct Stop { let at: Double; let pose: Pose; let easing: UnitCurve? }

    private static func curve(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> UnitCurve {
        .bezier(startControlPoint: UnitPoint(x: a, y: b), endControlPoint: UnitPoint(x: c, y: d))
    }
    private static let lift = curve(0.45, 0.05, 0.3, 1)
    private static let airborne = Pose(x: -54, y: -23)
    private static let takeOff = [
        Stop(at: 0, pose: Pose(), easing: lift), Stop(at: 0.34, pose: Pose(x: -17), easing: lift),
        Stop(at: 0.5, pose: Pose(x: -30, y: -6, turn: 13), easing: lift),
        Stop(at: 0.76, pose: Pose(x: -50, y: -29, turn: 9), easing: lift), Stop(at: 1, pose: airborne, easing: nil),
    ]
    private static let landing = [
        Stop(at: 0, pose: airborne, easing: curve(0.42, 0, 1, 1)),
        Stop(at: 0.26, pose: Pose(x: -160, y: -34, turn: 7), easing: nil),
        Stop(at: 0.27, pose: Pose(x: 300, y: -52, turn: -8), easing: curve(0.3, 0.3, 0.5, 1)),
        Stop(at: 0.78, pose: Pose(x: 22, y: -2, turn: 5), easing: .linear),
        Stop(at: 0.86, pose: Pose(x: 12), easing: .linear), Stop(at: 1, pose: Pose(), easing: nil),
    ]

    private var pose: Pose {
        let stops = on ? Self.takeOff : Self.landing
        let progress = passed / (on ? 1.25 : 1.6)
        guard let next = stops.firstIndex(where: { $0.at > progress }), next > 0 else { return stops[stops.count - 1].pose }
        let from = stops[next - 1], to = stops[next]
        let part = from.easing?.value(at: (progress - from.at) / (to.at - from.at)) ?? 0
        func between(_ a: Double, _ b: Double) -> Double { a + (b - a) * part }
        return Pose(x: between(from.pose.x, to.pose.x), y: between(from.pose.y, to.pose.y), turn: between(from.pose.turn, to.pose.turn))
    }

    /// How much of the "on" scene shows: 0 is the runway, 1 is the sky.
    private func risen(_ seconds: Double, after delay: Double = 0, _ easing: UnitCurve = .easeInOut) -> Double {
        let part = min(1, max(0, (passed - delay) / seconds))
        let done = part >= 1 ? 1 : easing.value(at: part)
        return on ? done : 1 - done
    }

    func draw(in base: GraphicsContext, size: CGSize) {
        var context = base
        let page = Path(CGRect(origin: .zero, size: size))
        let ground = night ? [Color(hex: 0x4A4F46), Color(hex: 0x3A3F37)] : [Color(hex: 0xEFE0C2), Color(hex: 0xE6D2AA)]
        context.fill(page, with: .linearGradient(Gradient(colors: ground), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        var above = context
        above.opacity = risen(0.6)
        above.fill(page, with: .linearGradient(
            Gradient(stops: [.init(color: Color(hex: 0x63B0DA), location: 0), .init(color: Color(hex: 0xB5DDEB), location: 0.55),
                             .init(color: Color(hex: 0xE6F4F4), location: 1)]),
            startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)))

        // Everything stands on the bottom edge, so the scene stays whole when large words make the card taller.
        context.translateBy(x: 0, y: size.height - 96)
        sun(context)
        let shown = risen(1.2, Self.curve(0.2, 0.7, 0.2, 1))
        cloud(context, x: 104, y: 62, width: 40, strength: 0.95, shown: shown)
        cloud(context, x: 44, y: 74, width: 30, strength: 0.7, shown: shown)
        cloud(context, x: size.width - 66, y: 78, width: 34, strength: 0.8, shown: shown)
        runway(context, width: size.width)
        plane(context)
    }

    private func circle(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
    }

    private func sun(_ context: GraphicsContext) {
        let up = risen(1, Self.curve(0.25, 1.2, 0.4, 1))
        let y: CGFloat = 70 + 34 * CGFloat(1 - up)
        let glow = Color(hex: 0xFFE296)
        context.fill(circle(26, y, 26), with: .radialGradient(
            Gradient(stops: [.init(color: glow.opacity(0.7 * min(1, max(0, up))), location: 0.4), .init(color: glow.opacity(0), location: 1)]),
            center: CGPoint(x: 26, y: y), startRadius: 0, endRadius: 26))
        context.fill(circle(26, y, 10), with: .color(Color(hex: 0xFFE7A3).opacity(0.9)))
    }

    private func cloud(_ base: GraphicsContext, x: CGFloat, y: CGFloat, width: CGFloat, strength: Double, shown: Double) {
        guard shown > 0 else { return }
        let height = width * 0.34
        let left: CGFloat = x - 54 * CGFloat(1 - shown)
        func puff(_ from: CGFloat, _ size: CGFloat, _ raised: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: from, y: y + height * (1 - raised) - size, width: size, height: size))
        }
        // One shape, so that the parts of a faint cloud do not show through each other.
        let whole = Path(roundedRect: CGRect(x: left, y: y, width: width, height: height), cornerRadius: height / 2)
            .union(puff(left + width * 0.22, width * 0.48, 0.22))
            .union(puff(left + width * 0.52, width * 0.34, 0.26))
        base.fill(whole, with: .color(.white.opacity(strength * shown)))
    }

    private func runway(_ context: GraphicsContext, width: CGFloat) {
        let shown = 1 - risen(0.6, Self.curve(0.5, 0, 0.3, 1))
        guard shown > 0 else { return }
        let top: CGFloat = 96 - 15 * CGFloat(shown)
        context.fill(Path(CGRect(x: 0, y: top, width: width, height: 16)), with: .color(Color(hex: 0xA89670)))
        for x in stride(from: CGFloat(0), to: width, by: 15) {
            context.fill(Path(CGRect(x: x, y: top + 6, width: 8, height: 1.8)), with: .color(.white.opacity(0.9)))
        }
    }

    /// 62 by 31, standing on the runway at (78, 50). It flies to the left.
    private func plane(_ base: GraphicsContext) {
        let green = Color(hex: 0x2F7A55), grey = Color(hex: 0xD9E3EA), glass = Color(hex: 0x55738A)
        // Up and down once in 3.4 seconds, gently, and only after the climb.
        let calm = on ? risen(0.6, after: 1.2) : 0
        let bob = calm * (1 - cos(bobbing * 2 * .pi / 3.4)) / 2
        let pose = self.pose
        var context = base
        context.translateBy(x: 78 + pose.x + 31, y: 50 + pose.y - 2.5 * bob + 15.5)
        context.rotate(by: .degrees(pose.turn + 1.5 * bob))
        context.translateBy(x: -31, y: -15.5)
        context.scaleBy(x: 62.0 / 64, y: 62.0 / 64)

        var shade = context
        shade.translateBy(x: 0, y: 3)
        shade.fill(PlaneShape.silhouette, with: .color(Color(hex: 0x0A1928).opacity(0.13)))

        var gear = context
        gear.translateBy(x: 0, y: -8 * risen(0.4, after: on ? 0.55 : 0.95))
        let leg = GraphicsContext.Shading.color(Color(hex: 0x4A5055)), tyre = GraphicsContext.Shading.color(Color(hex: 0x33383C))
        gear.fill(Path(CGRect(x: 12.35, y: 20, width: 1.3, height: 6)), with: leg)
        gear.fill(Path(CGRect(x: 32.35, y: 20, width: 1.3, height: 6.5)), with: leg)
        gear.fill(circle(13, 27.3, 2), with: tyre)
        gear.fill(circle(31.6, 27.8, 2.1), with: tyre)
        gear.fill(circle(35.2, 27.8, 2.1), with: tyre)

        context.fill(PlaneShape.tail, with: .color(green))
        context.fill(PlaneShape.body, with: .color(.white))
        context.fill(PlaneShape.belly, with: .color(grey))
        context.fill(PlaneShape.cockpit, with: .color(glass))
        for i in 0..<7 {
            let window = CGRect(x: 19 + 4 * CGFloat(i), y: 13.2, width: 2, height: 2.7)
            context.fill(Path(roundedRect: window, cornerRadius: 1), with: .color(glass))
        }
        context.fill(PlaneShape.wing, with: .color(grey))
        context.fill(Path(roundedRect: CGRect(x: 25.5, y: 20.4, width: 9.5, height: 4.6), cornerRadius: 2.3), with: .color(green))
        context.fill(PlaneShape.backWing, with: .color(grey))
    }
}

/// The plane's parts in a 64 by 32 box.
private enum PlaneShape {
    private enum Step {
        case move(CGFloat, CGFloat), line(CGFloat, CGFloat), quad(CGFloat, CGFloat, CGFloat, CGFloat)
        case curve(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat, CGFloat), close
    }
    private static func path(_ steps: [Step]) -> Path {
        Path { p in
            for step in steps {
                switch step {
                case .move(let x, let y): p.move(to: CGPoint(x: x, y: y))
                case .line(let x, let y): p.addLine(to: CGPoint(x: x, y: y))
                case .quad(let a, let b, let x, let y):
                    p.addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: a, y: b))
                case .curve(let a, let b, let c, let d, let x, let y):
                    p.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: a, y: b), control2: CGPoint(x: c, y: d))
                case .close: p.closeSubpath()
                }
            }
        }
    }

    static let tail = path([.move(44, 12.5), .line(53, 2.5), .quad(54, 1.5, 55.5, 1.5), .line(59, 1.5), .quad(60.2, 1.5, 59.9, 2.8),
                            .line(57, 14), .close])
    static let body = path([.move(3, 17.5), .curve(4, 13, 11, 10.8, 18, 10.8), .line(48, 10.8), .curve(54, 10.8, 59.5, 12.5, 61, 14.8),
                            .curve(61.7, 16.1, 60.4, 17.4, 58, 18.2), .curve(54, 19.7, 49, 20.8, 44, 20.8), .line(15, 20.8),
                            .curve(8, 20.8, 2.5, 20, 3, 17.5), .close])
    static let belly = path([.move(3, 17.7), .curve(5.5, 18.7, 10, 19, 15, 19), .line(46, 19), .curve(50.6, 19, 55, 18.4, 58.8, 17.6),
                             .curve(54.8, 19.6, 49, 20.8, 44, 20.8), .line(15, 20.8), .curve(8, 20.8, 2.6, 20.1, 3, 17.7), .close])
    static let cockpit = path([.move(8.5, 13.6), .quad(10.8, 12.3, 13.5, 11.9), .line(13, 14.5), .line(7.6, 14.5), .close])
    static let wing = path([.move(27, 17.5), .line(38.5, 17.5), .line(50, 27.5), .quad(50.7, 28.5, 49.3, 28.5), .line(45.1, 28.5),
                            .quad(43.8, 28.5, 42.8, 27.7), .close])
    static let backWing = path([.move(51, 14.2), .line(57.5, 14.2), .line(62, 18.2), .line(58, 18.2), .close])
    static let silhouette = tail.union(body).union(wing).union(backWing)
}
