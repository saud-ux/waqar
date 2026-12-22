import SwiftUI
import UIKit
import WaqarWords

/// D237: the first time the app finds the user's place, Home's photo gives way to the Kingdom's terrain
/// (design 86, without seas) while a radar turns over it (design 87 «١»). When the place comes, the beam
/// slows down onto it, the map comes closer, the gold pin drops, and the map fades from its edges toward
/// the pin, the pin last, with Home underneath (design 89 «٤»). Shown once; travelling never shows it.
struct WaqarFirstLocationMap: View {
    let moment: WaqarFirstLocationMoment
    /// The map's box, from the top of this view.
    let mapTop: CGFloat
    let mapHeight: CGFloat
    let onEnd: () -> Void

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let scene = WaqarFirstLocationScene(moment: moment, now: timeline.date)
                let frame = WaqarFirstLocationFrame(size: geo.size, mapTop: mapTop, mapHeight: mapHeight)
                layers(scene, frame)
                    .mask { edge(scene, frame) }
                    .opacity(scene.outsideOpacity)
            }
        }
        // The map is never mirrored; the words are placed by hand below.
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

    private static let page = WaqarHorizonPalette.page

    private func layers(_ scene: WaqarFirstLocationScene, _ frame: WaqarFirstLocationFrame) -> some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(stops: [.init(color: Color(light: 0xECE5D6, dark: 0x1E1B17), location: 0),
                                   .init(color: Color(light: 0xF3EDE2, dark: 0x1A1815), location: 0.7),
                                   .init(color: Self.page, location: 1)],
                           startPoint: .top, endPoint: .bottom)
            Canvas { context, _ in scene.draw(in: context, frame: frame) }
            // The status bar and the city in the corner stay readable over the map.
            LinearGradient(stops: [.init(color: Self.page, location: 0), .init(color: Self.page, location: 0.62),
                                   .init(color: Self.page.opacity(0), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: mapTop + 10)
            label(scene)
                .padding(.top, mapTop + 14)
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, alignment: WaqarWords.isRightToLeft ? .trailing : .leading)
        }
    }

    /// «نحدد موقعك…», then «لقيناك», then the city: each new line rises into the place of the last.
    private func label(_ scene: WaqarFirstLocationScene) -> some View {
        let step = scene.labelStep
        return ZStack {
            VStack(alignment: .leading, spacing: 1) {
                Text(step == 0 ? tr("نحدد موقعك…") : step == 1 ? tr("لقيناك") : scene.placeName)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(WaqarHorizonPalette.goldInk)
                if step == 2 {
                    Text(tr("حسب موقعك الحين"))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(WaqarHorizonPalette.muted)
                }
            }
            // A soft glow of the page colour, no box behind the words.
            .shadow(color: Self.page, radius: 1)
            .shadow(color: Self.page, radius: 3)
            .shadow(color: Self.page.opacity(0.9), radius: 6)
            .id(step)
            .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 10)),
                                    removal: .opacity.combined(with: .offset(y: -10))))
        }
        .animation(.easeOut(duration: 0.45), value: step)
        // The map is laid out left to right; the words keep the language's own direction.
        .environment(\.layoutDirection, .waqar)
    }

    /// Design «٤»: solid around the pin, fading outward, the circle closing on the pin.
    @ViewBuilder private func edge(_ scene: WaqarFirstLocationScene, _ frame: WaqarFirstLocationFrame) -> some View {
        let progress = CGFloat(scene.edgeProgress)
        if progress <= 0 {
            Color.black
        } else {
            let pin = frame.point(scene.pinX, scene.pinY, camera: scene.camera(frame))
            let far = max(hypot(pin.x, pin.y), hypot(frame.size.width - pin.x, pin.y),
                          hypot(pin.x, frame.size.height - pin.y), hypot(frame.size.width - pin.x, frame.size.height - pin.y))
            let solid = (far + 30) * (1 - progress) - 40
            let outer = solid + 90
            let stops: [Gradient.Stop] = solid >= 0
                ? [Gradient.Stop(color: Color.black, location: 0), Gradient.Stop(color: Color.black, location: solid / outer),
                   Gradient.Stop(color: Color.clear, location: 1)]
                : [Gradient.Stop(color: Color.black.opacity(Double(1 + solid / 90)), location: 0),
                   Gradient.Stop(color: Color.clear, location: 1)]
            if outer <= 0 {
                Color.clear
            } else {
                RadialGradient(stops: stops,
                               center: UnitPoint(x: pin.x / max(frame.size.width, 1), y: pin.y / max(frame.size.height, 1)),
                               startRadius: 0, endRadius: outer)
            }
        }
    }
}

/// Where the map's units land in the view: the design's 240 × 210 box, centred and at the top of the
/// map's box (`xMidYMin meet`), moved and scaled by the camera.
struct WaqarFirstLocationFrame {
    let size: CGSize
    let mapTop: CGFloat
    let mapHeight: CGFloat

    /// Points per map unit with the camera at rest.
    var unit: CGFloat { min(size.width / 240, mapHeight / 210) }
    var left: CGFloat { (size.width - 240 * unit) / 2 }

    struct Camera { let x: CGFloat; let y: CGFloat; let zoom: CGFloat }

    /// The camera's shift (as CSS `translate(...) scale(...)` with the origin at the box's corner) that
    /// puts map point (x, y) in the middle of the box at `zoom`.
    func shift(_ camera: Camera) -> (x: CGFloat, y: CGFloat) {
        (size.width / 2 - (left + camera.x * unit) * camera.zoom, mapHeight / 2 - camera.y * unit * camera.zoom)
    }

    func point(_ x: Double, _ y: Double, camera: (shift: (x: CGFloat, y: CGFloat), zoom: CGFloat)) -> CGPoint {
        CGPoint(x: camera.shift.x + (left + CGFloat(x) * unit) * camera.zoom,
                y: mapTop + camera.shift.y + CGFloat(y) * unit * camera.zoom)
    }
}

/// One moment of the first-location map. The same numbers as `FirstLocationMap.kt`.
struct WaqarFirstLocationScene {
    static func mapX(_ longitude: Double) -> Double { (longitude - 34.3) * 10.9 }
    static func mapY(_ latitude: Double) -> Double { (32.4 - latitude) * 12.1 }
    /// The radar's middle and reach, in map units.
    static let centerX = 120.0, centerY = 99.0, reach = 98.0
    /// The terrain picture covers these map units.
    static let picture = CGRect(x: -8, y: -8, width: 256, height: 226)
    /// Degrees a second while it looks; at least this long before it may slow down; then this long to stop.
    static let spin = 560.0 / 2.6
    static let firstLook = 2.6
    static let settle = 1.7
    static let closeZoom = 2.5
    /// After the beam stops: it fades, the map comes closer, the pin drops, the edges fade, the end.
    static let finish = 0.5
    static let zoomAt = 0.8, zoomFor = 1.3
    static let dropAt = 2.0
    static let edgeAt = 3.3, edgeFor = 1.0

    /// The design's cities: name, latitude, longitude, and where the name sits from the dot.
    struct Place { let name: String; let latitude: Double; let longitude: Double; let dy: Double; let dx: Double }
    static let places = [
        Place(name: "الرياض", latitude: 24.71, longitude: 46.68, dy: 9, dx: 0),
        Place(name: "مكة", latitude: 21.39, longitude: 39.86, dy: 9, dx: 2),
        Place(name: "المدينة", latitude: 24.47, longitude: 39.61, dy: 9, dx: 0),
        Place(name: "جدة", latitude: 21.49, longitude: 39.19, dy: -4, dx: -8),
        Place(name: "الدمام", latitude: 26.42, longitude: 50.09, dy: -4, dx: -9),
        Place(name: "بريدة", latitude: 26.33, longitude: 43.97, dy: 2.5, dx: -11),
        Place(name: "أبها", latitude: 18.22, longitude: 42.5, dy: 2.5, dx: -10),
        Place(name: "تبوك", latitude: 28.38, longitude: 36.57, dy: 9, dx: 0),
        Place(name: "حائل", latitude: 27.52, longitude: 41.69, dy: 9, dx: 0),
        Place(name: "جازان", latitude: 16.89, longitude: 42.55, dy: 7, dx: -7),
        Place(name: "نجران", latitude: 17.49, longitude: 44.13, dy: 2.5, dx: 11),
        Place(name: "الأحساء", latitude: 25.38, longitude: 49.59, dy: 9, dx: 0),
        Place(name: "الزلفي", latitude: 26.3, longitude: 44.8, dy: -4.5, dx: 4),
    ]

    /// Decoded once; the same picture as Android's.
    private static let terrainImage: Image? = {
        guard let url = Bundle.main.url(forResource: "waqar_saudi_terrain", withExtension: "webp"),
              let picture = UIImage(contentsOfFile: url.path) else { return nil }
        return Image(uiImage: picture)
    }()

    /// Seconds since the search began.
    let elapsed: Double
    /// When the beam begins to slow down, and the angle it stops at; nil while still looking.
    private let settleStart: Double?
    private let stopAngle: Double
    let pinX: Double
    let pinY: Double
    let placeName: String
    /// The place is outside the map: the map simply fades away once it is known.
    let outside: Bool

    init(moment: WaqarFirstLocationMoment, now: Date) {
        switch moment {
        case .scanning(let since):
            elapsed = max(0, now.timeIntervalSince(since))
            settleStart = nil
            stopAngle = 0
            pinX = Self.centerX
            pinY = Self.centerY
            placeName = ""
            outside = false
        case .found(let since, let at, let latitude, let longitude, let name):
            elapsed = max(0, now.timeIntervalSince(since))
            let start = max(at.timeIntervalSince(since), Self.firstLook)
            let x = Self.mapX(longitude), y = Self.mapY(latitude)
            let from = Self.spin * start
            var target = Self.angle(x, y)
            while target < from + 220 { target += 360 }
            settleStart = start
            pinX = x
            pinY = y
            placeName = name
            outside = Self.isOutside(latitude: latitude, longitude: longitude)
            stopAngle = target
        }
    }

    /// When Home has the screen back.
    static func end(of moment: WaqarFirstLocationMoment) -> Date? {
        guard case .found(let since, let at, let latitude, let longitude, _) = moment else { return nil }
        let start = max(at.timeIntervalSince(since), firstLook)
        let outside = isOutside(latitude: latitude, longitude: longitude)
        return since.addingTimeInterval(outside ? start + 0.6 : start + settle + edgeAt + edgeFor)
    }

    /// Far outside the Kingdom's map (a traveller's first launch abroad).
    static func isOutside(latitude: Double, longitude: Double) -> Bool {
        !(34.0...56.5).contains(longitude) || !(15.5...32.6).contains(latitude)
    }

    private static func angle(_ x: Double, _ y: Double) -> Double {
        let degrees = atan2(y - centerY, x - centerX) * 180 / .pi
        return degrees < 0 ? degrees + 360 : degrees
    }

    private static func clamp(_ value: Double) -> Double { min(1, max(0, value)) }
    private static func curve(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> UnitCurve {
        .bezier(startControlPoint: UnitPoint(x: a, y: b), endControlPoint: UnitPoint(x: c, y: d))
    }
    private static let cameraCurve = curve(0.6, 0, 0.2, 1)
    private static let cssEase = curve(0.25, 0.1, 0.25, 1)
    private static let drop = curve(0.3, 1.7, 0.5, 1)
    private static let easeOut = curve(0, 0, 0.58, 1)

    /// Seconds since the beam stopped; negative before.
    private var afterStop: Double { settleStart.map { elapsed - $0 - Self.settle } ?? -1 }

    func beamAngle(at time: Double) -> Double {
        guard let start = settleStart, time > start else { return Self.spin * time }
        let from = Self.spin * start
        let part = Self.clamp((time - start) / Self.settle)
        return from + (stopAngle - from) * (1 - pow(1 - part, 3))
    }

    var outsideOpacity: Double {
        guard outside, let start = settleStart else { return 1 }
        return 1 - Self.clamp((elapsed - start) / 0.6)
    }

    /// 0 «نحدد موقعك…», 1 «لقيناك», 2 the city.
    var labelStep: Int {
        guard !outside else { return 0 }
        let after = afterStop
        return after < Self.finish ? 0 : after < Self.dropAt ? 1 : 2
    }

    var edgeProgress: Double {
        guard !outside, settleStart != nil else { return 0 }
        let part = Self.clamp((afterStop - Self.edgeAt) / Self.edgeFor)
        return part < 0.5 ? 2 * part * part : 1 - pow(-2 * part + 2, 2) / 2
    }

    /// The camera now: at rest on the radar's middle, then closing in on the pin.
    func camera(_ frame: WaqarFirstLocationFrame) -> (shift: (x: CGFloat, y: CGFloat), zoom: CGFloat) {
        let rest = frame.shift(.init(x: CGFloat(Self.centerX), y: CGFloat(Self.centerY), zoom: 1))
        let close = frame.shift(.init(x: CGFloat(pinX), y: CGFloat(pinY), zoom: CGFloat(Self.closeZoom)))
        let part = outside ? 0 : CGFloat(Self.cameraCurve.value(at: Self.clamp((afterStop - Self.zoomAt) / Self.zoomFor)))
        return (shift: (x: rest.x + (close.x - rest.x) * part, y: rest.y + (close.y - rest.y) * part),
                zoom: 1 + CGFloat(Self.closeZoom - 1) * part)
    }

    /// How brightly a city glows after the beam went over it: held 0.42 s, then fading for 0.9 s.
    private func glow(_ angle: Double) -> Double {
        let last = settleStart.map { min(elapsed, $0 + Self.settle) } ?? elapsed
        var back = elapsed - last
        while back <= 1.32 {
            let time = elapsed - back
            if time < 0 { break }
            var behind = (beamAngle(at: time) - angle).truncatingRemainder(dividingBy: 360)
            if behind < 0 { behind += 360 }
            if behind < 9 { return back <= 0.42 ? 1 : max(0, 1 - (back - 0.42) / 0.9) }
            back += 1.0 / 60
        }
        return 0
    }

    // MARK: Drawing

    private static let gold = Color(hex: 0xB5873F)
    private static let beamGold = Color(hex: 0xD9B56E)
    private static let halo = Color(hex: 0xF5F0E8)

    func draw(in context: GraphicsContext, frame: WaqarFirstLocationFrame) {
        let camera = self.camera(frame)
        let scale = frame.unit * camera.zoom
        func at(_ x: Double, _ y: Double) -> CGPoint { frame.point(x, y, camera: camera) }

        if let terrain = Self.terrainImage {
            let corner = at(Double(Self.picture.minX), Double(Self.picture.minY))
            context.draw(terrain, in: CGRect(x: corner.x, y: corner.y,
                                             width: Self.picture.width * scale, height: Self.picture.height * scale))
        }

        let after = afterStop
        let stopped = settleStart != nil && after >= 0 && !outside
        let pin = at(pinX, pinY)

        // The radar's rings and cross, which close in on the place once the beam stops.
        let collapse = stopped ? Self.cameraCurve.value(at: Self.clamp(after / 0.8)) : 0
        if collapse < 1 {
            var rings = context
            rings.opacity = 1 - collapse
            let shrink = 1 - 0.96 * collapse
            func ringPoint(_ x: Double, _ y: Double) -> CGPoint {
                let p = at(x, y)
                return CGPoint(x: pin.x + (p.x - pin.x) * CGFloat(shrink), y: pin.y + (p.y - pin.y) * CGFloat(shrink))
            }
            let middle = ringPoint(Self.centerX, Self.centerY)
            let size = scale * CGFloat(shrink)
            for radius in [24.0, 48, 72, 96] {
                let r = CGFloat(radius) * size
                rings.stroke(Path(ellipseIn: CGRect(x: middle.x - r, y: middle.y - r, width: 2 * r, height: 2 * r)),
                             with: .color(Self.gold.opacity(0.3)),
                             style: StrokeStyle(lineWidth: 0.6 * size, dash: [1.4 * size, 2.4 * size]))
            }
            var cross = Path()
            cross.move(to: ringPoint(Self.centerX - Self.reach, Self.centerY))
            cross.addLine(to: ringPoint(Self.centerX + Self.reach, Self.centerY))
            cross.move(to: ringPoint(Self.centerX, Self.centerY - Self.reach))
            cross.addLine(to: ringPoint(Self.centerX, Self.centerY + Self.reach))
            rings.stroke(cross, with: .color(Self.gold.opacity(0.22)), lineWidth: 0.5 * size)
        }

        // The beam and the fading trail behind it.
        let beamFade = stopped ? Self.cssEase.value(at: Self.clamp((after - Self.finish) / 0.5)) : 0
        if beamFade < 1 {
            var beam = context
            beam.opacity = 1 - beamFade
            let middle = at(Self.centerX, Self.centerY)
            let reach = CGFloat(Self.reach) * scale
            let heading = beamAngle(at: elapsed)
            func onEdge(_ degrees: Double) -> CGPoint {
                let radians = degrees * .pi / 180
                return CGPoint(x: middle.x + reach * CGFloat(cos(radians)), y: middle.y + reach * CGFloat(sin(radians)))
            }
            for slice in 0..<16 {
                var wedge = Path()
                wedge.move(to: middle)
                for step in 0...3 { wedge.addLine(to: onEdge(heading - Double(slice + 1) * 3 + Double(step))) }
                wedge.closeSubpath()
                beam.fill(wedge, with: .color(Self.beamGold.opacity(0.4 * (1 - Double(slice) / 16))))
            }
            var line = Path()
            line.move(to: middle)
            line.addLine(to: onEdge(heading))
            beam.stroke(line, with: .color(Self.gold), lineWidth: 1.3 * scale)
            beam.fill(Path(ellipseIn: CGRect(x: middle.x - 2 * scale, y: middle.y - 2 * scale, width: 4 * scale, height: 4 * scale)),
                      with: .color(Self.gold))
        }

        // The cities: they glow as the beam passes; once found, all but yours step back.
        let found = stopped ? Self.cssEase.value(at: Self.clamp((after - Self.finish) / 0.5)) : 0
        let mine: Int? = stopped ? Self.places.firstIndex(where: { place in
            hypot(Self.mapX(place.longitude) - pinX, Self.mapY(place.latitude) - pinY) < 4
        }) : nil
        for (index, place) in Self.places.enumerated() {
            let x = Self.mapX(place.longitude), y = Self.mapY(place.latitude)
            let isMine = index == mine
            let shine = isMine ? 0 : glow(Self.angle(x, y))
            var layer = context
            layer.opacity = isMine ? 1 : 1 - 0.82 * found
            let dot = at(x, y)
            let radius = CGFloat(isMine ? 3.4 : 2.2 + 1.6 * shine) * scale
            let circle = Path(ellipseIn: CGRect(x: dot.x - radius, y: dot.y - radius, width: 2 * radius, height: 2 * radius))
            layer.fill(circle, with: .color(isMine ? Color(hex: 0x254D32) : shine > 0.5 ? Color(hex: 0xF3D28C) : Color(hex: 0xFFF8EC)))
            layer.stroke(circle, with: .color(isMine ? Color.white : Color(hex: 0x3A2D20)), lineWidth: (isMine ? 0.8 : 0.6) * scale)

            var words = layer
            words.addFilter(.shadow(color: Self.halo.opacity(0.95), radius: 1))
            words.addFilter(.shadow(color: Self.halo.opacity(0.8), radius: 3))
            let ink = isMine ? Color(hex: 0x183F29) : shine > 0.5 ? Color.black : Color(hex: 0x3A2D20)
            let text = words.resolve(Text(tr(place.name))
                .font(.system(size: 6.6 * scale, weight: isMine || shine > 0.5 ? .bold : .medium))
                .foregroundStyle(ink))
            // As in the design's SVG: centred, with the baseline on the point.
            let anchor = at(x + place.dx, y + place.dy)
            let room = CGSize(width: 200 * scale, height: 40 * scale)
            let size = text.measure(in: room)
            let baseline = text.firstBaseline(in: room)
            words.draw(text, in: CGRect(x: anchor.x - size.width / 2, y: anchor.y - baseline, width: size.width, height: size.height))
        }

        guard stopped else { return }

        // Two rings spread from the pin as it lands.
        for delay in [0.0, 0.4] {
            let local = after - Self.dropAt - delay
            guard local >= 0, local < 2.6 else { continue }
            let part = Self.easeOut.value(at: local.truncatingRemainder(dividingBy: 1.3) / 1.3)
            let size = CGFloat(0.6 + 6.4 * part)
            let r = 4 * size * scale
            context.stroke(Path(ellipseIn: CGRect(x: pin.x - r, y: pin.y - r, width: 2 * r, height: 2 * r)),
                           with: .color(Self.gold.opacity(0.95 * (1 - part))), lineWidth: 0.8 * size * scale)
        }

        // The gold pin drops onto the place.
        let dropTime = after - Self.dropAt
        if dropTime >= 0 {
            var drop = context
            drop.opacity = Self.clamp(dropTime / 0.2)
            let fall = CGFloat(-26 * (1 - Self.drop.value(at: Self.clamp(dropTime / 0.6))))
            drop.translateBy(x: pin.x, y: pin.y + fall * scale)
            drop.scaleBy(x: 0.62 * scale, y: 0.62 * scale)
            drop.translateBy(x: -12, y: -22)
            drop.fill(Self.pinShape, with: .color(Self.gold), style: FillStyle(eoFill: true))
            drop.stroke(Self.pinShape, with: .color(Color.white), lineWidth: 1)
        }
    }

    /// The design's pin on a 24-point square, its tip at (12, 22), with the round hole.
    private static let pinShape: Path = {
        var path = Path()
        let k: CGFloat = 3.866
        path.move(to: CGPoint(x: 5, y: 9))
        path.addCurve(to: CGPoint(x: 12, y: 22), control1: CGPoint(x: 5, y: 14), control2: CGPoint(x: 12, y: 22))
        path.addCurve(to: CGPoint(x: 19, y: 9), control1: CGPoint(x: 12, y: 22), control2: CGPoint(x: 19, y: 14))
        path.addCurve(to: CGPoint(x: 12, y: 2), control1: CGPoint(x: 19, y: 9 - k), control2: CGPoint(x: 12 + k, y: 2))
        path.addCurve(to: CGPoint(x: 5, y: 9), control1: CGPoint(x: 12 - k, y: 2), control2: CGPoint(x: 5, y: 9 - k))
        path.closeSubpath()
        path.addEllipse(in: CGRect(x: 9.5, y: 6.5, width: 5, height: 5))
        return path
    }()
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
