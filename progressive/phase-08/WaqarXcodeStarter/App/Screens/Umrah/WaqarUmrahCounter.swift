import Foundation

// D228: the tawaf and the sa'i count their rounds by themselves, but only when the readings leave no
// doubt; otherwise the phone asks «خلصت الشوط؟». This is the engine of the owner-approved mockup
// (app-designs/src/3-umrah-auto.html, between ENGINE-START and ENGINE-END), with three additions: the
// rounds start at the real Black Stone line (not where «ابدأ العمرة» was pressed), a start after that
// line is reported, and a phone without motion readings asks every round. It is the same engine as
// Android's `UmrahCounter.kt` (android/core), where it is tested with the mockup's simulator; change
// both together.

/// Where the Haram's places are, and the flat frames the counters work in.
enum WaqarHaram {
    // OpenStreetMap, read 2026-12-21 (© OpenStreetMap contributors, ODbL):
    //  - the Kaaba, way 103914569, whose corner nodes are the four corners below;
    //  - the Black Stone corner, node 1199442721 «الحجر الأسود»;
    //  - the green light on the mataf wall that marks the start and end of a round, node 5868939385;
    //  - As-Safa, node 4589923995, and Al-Marwa, node 4589923996 (the two hills, natural=peak).
    // The two hills are 375 m apart in a straight line; the Mas'a floor is often quoted as about 395 m.
    private static let shami = (21.4225371, 39.8261095)
    private static let iraqi = (21.4225861, 39.8261922)
    private static let ownBlackStone = (21.4224985, 39.8262546)
    private static let yemeni = (21.4224468, 39.8261735)
    private static let ownGreenLight = (21.4222904, 39.8268401)
    private static let ownSafa = (21.4217996, 39.8274307)
    private static let ownMarwa = (21.4251754, 39.8271276)

    /// D243: the app's own four points; `points` is what the counters use (the control panel's, within 5 m).
    static let ownPoints = WaqarUmrahPoints(blackStone: .init(lat: ownBlackStone.0, lon: ownBlackStone.1),
                                            greenLight: .init(lat: ownGreenLight.0, lon: ownGreenLight.1),
                                            safa: .init(lat: ownSafa.0, lon: ownSafa.1),
                                            marwa: .init(lat: ownMarwa.0, lon: ownMarwa.1))
    static var points = ownPoints
    private static var blackStone: (Double, Double) { (points.blackStone.lat, points.blackStone.lon) }
    private static var greenLight: (Double, Double) { (points.greenLight.lat, points.greenLight.lon) }
    static var safa: (Double, Double) { (points.safa.lat, points.safa.lon) }
    static var marwa: (Double, Double) { (points.marwa.lat, points.marwa.lon) }

    /// The middle of the Kaaba: the mean of its four corners (the app's own, D243).
    static let kaaba = ((shami.0 + iraqi.0 + ownBlackStone.0 + yemeni.0) / 4, (shami.1 + iraqi.1 + ownBlackStone.1 + yemeni.1) / 4)

    private static let metresPerDegreeLat = 110_748.0
    private static let metresPerDegreeLon = 111_320.0 * cos(kaaba.0 * .pi / 180)

    /// Metres east and north of the Kaaba's middle.
    static func tawafPoint(lat: Double, lon: Double) -> (x: Double, y: Double) {
        ((lon - kaaba.1) * metresPerDegreeLon, (lat - kaaba.0) * metresPerDegreeLat)
    }

    // D243: worked out from `points` each time, so a change from the panel is used at once.
    private static var stone: (x: Double, y: Double) { tawafPoint(lat: blackStone.0, lon: blackStone.1) }
    private static var light: (x: Double, y: Double) { tawafPoint(lat: greenLight.0, lon: greenLight.1) }
    private static var lineDirection: (x: Double, y: Double) {
        let stone = Self.stone, light = Self.light
        let x = light.x - stone.x, y = light.y - stone.y, n = hypot(x, y)
        return (x / n, y / n)
    }

    /// The Black Stone corner seen from the Kaaba's middle (about −15°, east-south-east).
    static var stoneAngle: Double { atan2(stone.y, stone.x) }
    private static var stoneRadius: Double { hypot(stone.x, stone.y) }

    /// The angle at which the Black Stone line (from the corner out to the green light) crosses the
    /// circle of radius `r` around the middle; a little off a radius, so far out it is a few degrees later.
    static func lineAngle(_ r: Double) -> Double {
        let stone = Self.stone, lineDirection = Self.lineDirection, stoneRadius = Self.stoneRadius
        if r <= stoneRadius { return atan2(stone.y, stone.x) }
        let b = stone.x * lineDirection.x + stone.y * lineDirection.y
        let t = -b + (b * b - (stoneRadius * stoneRadius - r * r)).squareRoot()
        return atan2(stone.y + t * lineDirection.y, stone.x + t * lineDirection.x)
    }

    private static var safaPoint: (x: Double, y: Double) { tawafPoint(lat: safa.0, lon: safa.1) }
    private static var marwaPoint: (x: Double, y: Double) { tawafPoint(lat: marwa.0, lon: marwa.1) }
    private static var saiAxis: (x: Double, y: Double) {
        let safaPoint = Self.safaPoint, marwaPoint = Self.marwaPoint
        return (x: marwaPoint.x - safaPoint.x, y: marwaPoint.y - safaPoint.y)
    }

    /// Safa to Marwa in a straight line, about 375 m.
    static var saiLength: Double { let axis = Self.saiAxis; return hypot(axis.x, axis.y) }

    /// Metres from Safa towards Marwa along the Mas'a, and metres to the side of its line.
    static func saiPoint(lat: Double, lon: Double) -> (x: Double, y: Double) {
        let p = tawafPoint(lat: lat, lon: lon)
        let safaPoint = Self.safaPoint, saiAxis = Self.saiAxis, saiLength = hypot(saiAxis.x, saiAxis.y)
        let x = p.x - safaPoint.x, y = p.y - safaPoint.y
        let ux = saiAxis.x / saiLength, uy = saiAxis.y / saiLength
        return (x * ux + y * uy, -x * uy + y * ux)
    }

    /// Within this of the Kaaba's middle a fix is in the mataf, its floors and roof included.
    static let matafRadius = 160.0
    /// A fix more than this to the side of the Mas'a or past its ends is not in the Mas'a.
    static let masaaSlack = 70.0
}

/// A location fix in a counter's frame, with the phone's own accuracy radius.
struct WaqarUmrahFix: Equatable {
    var x: Double
    var y: Double
    var accuracy: Double
}

/// One tick: metres walked by steps, the body's turn (radians, anticlockwise positive), the latest fix.
struct WaqarUmrahReading {
    var step: Double
    var turn: Double
    var fix: WaqarUmrahFix?
}

enum WaqarCountMode: Int, CaseIterable, Identifiable {
    /// «يعدّ تلقائيًا»: counts a round when it is certain, asks when not.
    case auto = 0
    /// «أكّد كل شوط بضغطة»: never counts alone; asks after every round.
    case confirm = 1
    /// «أعدّ بنفسي»: as before D228, the user's taps only, no location.
    case manual = 2

    var id: Int { rawValue }
}

enum WaqarRoundEvent { case auto, ask, yes, no, plus, undo, lateStart }

private let fullTurn = 2 * Double.pi
private let degree = Double.pi / 180

private func wrapAngle(_ a: Double) -> Double {
    var x = (a + .pi).truncatingRemainder(dividingBy: fullTurn)
    if x < 0 { x += fullTurn }
    return x - .pi
}

private func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double { max(lo, min(hi, v)) }

/// The count, and the rounds waiting for the user's answer. Subclassed by the tawaf and the sa'i.
class WaqarRoundCounter {
    fileprivate(set) var count = 0
    fileprivate(set) var pending = 0
    var mode: WaqarCountMode = .auto
    /// True after «لا»: the next round is asked about, never counted alone.
    fileprivate(set) var refused = false
    /// False when the phone gives no steps or turns: then every round is asked about.
    var motion = true
    var onEvent: ((WaqarRoundEvent) -> Void)?

    var total: Int { count + pending }
    var done: Bool { count >= WaqarUmrahProgress.rounds }
    /// How far the round being walked is, 0…1.
    var progress: Double { 0 }
    /// The round looks complete and the counter is making sure («يتأكد من الشوط…»).
    var checking: Bool { false }

    func update(dt: Double, reading: WaqarUmrahReading) {}
    fileprivate func next() {}
    fileprivate func back() {}
    fileprivate func confirmed() {}
    fileprivate func sure(_ strong: Bool) -> Bool { strong }
    func plus() {}
    func undo() {}
    /// Back from «أعدّ بنفسي», or after the app was closed: the next round is asked about.
    func resume() {}

    fileprivate func emit(_ event: WaqarRoundEvent) { onEvent?(event) }

    /// A round ended by the readings: counted alone only when `strong` and nothing else is in doubt.
    fileprivate func settle(_ strong: Bool) {
        guard total < WaqarUmrahProgress.rounds else { return }
        if sure(strong), motion, pending == 0, !refused, mode == .auto {
            count += 1; next(); emit(.auto)
        } else {
            pending += 1; next(); emit(.ask)
        }
    }

    /// «نعم، أنهيته»
    func yes() {
        guard pending > 0 else { return }
        pending -= 1; count += 1; refused = false; confirmed(); emit(.yes)
    }

    /// «لا»
    func no() {
        guard pending > 0 else { return }
        pending = 0; back(); refused = true; emit(.no)
    }
}

/// The tawaf: the angle walked around the Kaaba's middle, from the fixes (`a`) and from the body's turns
/// (`f`), which must agree. A round counts alone only when both passed the Black Stone line by a margin,
/// the fixes were good and steady through the round, and the steps fit the arc.
final class WaqarTawafCounter: WaqarRoundCounter {
    private(set) var a = 0.0
    private(set) var f = 0.0
    private var base = 0
    private var px = 0.0, py = 0.0, hasPoint = false
    private var ratio = 3.0, acc = 10.0, still = 0.0, snooze = -1e9
    private var odo = 0.0, mark = 0.0, prevMark = 0.0
    private var laps: [Double] = []
    private var zx = 0.0, zy = 0.0, zt = 0
    private var r: Double?
    private var noAt: Double?
    private var redo = false
    private(set) var aligned = false
    private var firstAsk = false
    private var starts: [(angle: Double, doubt: Double)] = []
    /// How far past the Black Stone line «ابدأ العمرة» was pressed (radians); nil until known.
    private(set) var lateBy: Double?

    private var minRatio = 9.0, gapMax = 0.0, gap = 0.0, dist = 0.0, split = 0.0, arc = 0.0, seen = 0, gapAF = 0.0

    private func fresh() { minRatio = 9; gapMax = 0; gap = 0; dist = 0; split = 0; arc = 0; seen = 0; gapAF = 0 }

    override var progress: Double { clamp((f - Double(base) * fullTurn) / fullTurn, 0, 1) }
    /// Before the first Black Stone line: the walking so far is not a round.
    var beforeFirstLine: Bool { aligned && count == 0 && pending == 0 && f < 0 }
    override var checking: Bool { pending == 0 && !done && f >= Double(base + 1) * fullTurn - 0.05 }

    override fileprivate func next() {
        laps.append(odo - mark); prevMark = mark; mark = odo; base += 1; firstAsk = false; fresh(); sync()
    }

    private var lap: Double {
        let sorted = laps.sorted()
        return sorted.isEmpty ? 1e9 : sorted[sorted.count / 2]
    }

    override fileprivate func back() {
        base = count
        if !laps.isEmpty { laps.removeLast(); mark = prevMark }
        noAt = odo; f = min(f, Double(base + 1) * fullTurn - 15 * degree); fresh(); minRatio = 0; sync()
    }

    override fileprivate func confirmed() {
        if f < Double(base) * fullTurn { f = Double(base) * fullTurn }
        snooze = -1e9; sync()
    }

    private func sync() { a = f + wrapAngle(a - f) }

    private var clean: Bool {
        seen > 20 && minRatio >= 2 && gapMax <= clamp(0.5 * (r ?? 10), 12, 30) && split < 75 * degree && dist >= 0.6 * arc
    }

    override fileprivate func sure(_ strong: Bool) -> Bool { strong && !firstAsk }

    private func angleOf(_ x: Double, _ y: Double) -> Double { atan2(y, x) - WaqarHaram.lineAngle(hypot(x, y)) }

    /// Places the walk against the Black Stone line from the first three good fixes (10 m or better and
    /// three times nearer than the Kaaba's middle). Before the line: the walk to it is not a round. Within
    /// the fixes' error of it: the first round is asked about. Up to 120° past it: this round is not counted
    /// (`.lateStart`) and the first round starts at the next line.
    private func align(_ fix: WaqarUmrahFix) {
        let r0 = hypot(fix.x, fix.y)
        let here = wrapAngle(angleOf(fix.x, fix.y))
        if abs(f) >= 90 * degree || total > 0 {
            a = Double(base) * fullTurn + (here < -0.3 ? here + fullTurn : here); f = a; firstAsk = true; aligned = true; place(fix)
            return
        }
        guard fix.accuracy <= 10, r0 >= 3 * fix.accuracy else { return }
        starts.append((wrapAngle(here - f), 2.5 * fix.accuracy / r0))
        guard starts.count >= 3 else { return }
        let mean = atan2(starts.reduce(0) { $0 + sin($1.angle) }, starts.reduce(0) { $0 + cos($1.angle) })
        let spread = starts.map { abs(wrapAngle($0.angle - mean)) }.max() ?? 0
        let doubt = max(starts.map { $0.doubt }.max() ?? 0, 5 * degree) + spread
        let placed: Double
        if mean < -doubt { placed = mean } else if mean <= doubt { firstAsk = true; placed = mean } else { placed = mean - fullTurn }
        a = placed + f; f = a; aligned = true; place(fix)
        if mean > doubt, mean <= 120 * degree { lateBy = mean; emit(.lateStart) }
    }

    private func place(_ fix: WaqarUmrahFix) { px = fix.x; py = fix.y; hasPoint = true }

    override func update(dt: Double, reading s: WaqarUmrahReading) {
        guard !done, mode != .manual else { return }
        dist += s.step; odo += s.step; still = s.step > 0 ? 0 : still + dt
        if s.step > 0 { f += s.turn }
        gap += dt; gapMax = max(gapMax, gap)
        if let fix = s.fix, hypot(fix.x, fix.y) <= WaqarHaram.matafRadius {
            if !aligned { align(fix) }
            let tau = clamp(fix.accuracy * 0.7, 3, 15)
            if !hasPoint { place(fix) }
            if redo {
                redo = false
                let ang = wrapAngle(angleOf(fix.x, fix.y))
                a = Double(base) * fullTurn + (ang < -0.3 ? ang + fullTurn : ang); f = a
            }
            let g = 1 - exp(-min(gap, 30) / tau)
            px += g * (fix.x - px); py += g * (fix.y - py); gap = 0; seen += 1
            let rr = hypot(px, py)
            acc += 0.2 * (fix.accuracy - acc); r = rr
            ratio += 0.2 * (rr / fix.accuracy - ratio); minRatio = min(minRatio, ratio)
            if aligned { trackAngles(fix, rr) }
        }
        decide(dt)
    }

    private func trackAngles(_ fix: WaqarUmrahFix, _ rr: Double) {
        let d = wrapAngle(angleOf(px, py) - a)
        a += d; arc += rr * abs(d)
        if !motion {
            f = a
        } else if ratio > 2 {
            let sg = 1 / ratio
            f += 0.1 / (1 + pow(sg / 0.22, 4)) * wrapAngle(a - f)
        } else if still < 10 {
            // Weak fixes: turned back by the body's own turn and averaged, the error fades and the direction stays.
            let turnBack = -f - WaqarHaram.lineAngle(hypot(fix.x, fix.y))
            let c = cos(turnBack), q = sin(turnBack)
            let u = fix.x * c - fix.y * q, v = fix.x * q + fix.y * c
            zt = min(zt + 1, 150)
            zx += (u - zx) / Double(zt); zy += (v - zy) / Double(zt)
            let m = hypot(zx, zy)
            let snr = m / (fix.accuracy / 1.5 * (40 / (40 + Double(zt))).squareRoot())
            if zt > 40, snr > 1.2 {
                let e = atan2(zy, zx) * min(1, (snr / 3) * (snr / 3)) / 40
                f += e
                let ca = cos(-e), sb = sin(-e), ox = zx
                zx = ox * ca - zy * sb; zy = ox * sb + zy * ca
            }
        }
        gapAF += 0.12 * (abs(a - f) - gapAF); split = max(split, gapAF)
    }

    private func decide(_ dt: Double) {
        let radius = r ?? 10
        let goal = Double(base + 1) * fullTurn
        let margin = clamp(4 * acc / radius, 15 / radius, 2.1)
        if f < snooze { return }
        if clean, !refused {
            if a >= goal + margin, f >= goal - 0.3 { return settle(true) }
            if max(a, f) >= goal + margin + 60 * degree { return settle(false) }
        } else if f >= goal + 10 * degree { return settle(false) }
        // The safety valve: walked longer than a usual round and nothing showed, so it asks.
        let walked = odo - mark
        let lastNo = noAt ?? -99
        if walked > 1.3 * lap, odo > lastNo + 40 { return settle(false) }
        if total == 6, still > 20, odo > lastNo + 3 || (still > 60 && still - dt <= 60), odo - mark > 30,
           f >= goal - (clean && !refused ? 0.25 : 1.75) || (!clean && walked > (still > 45 ? 0.5 : 0.85) * lap) {
            return settle(false)
        }
        if !clean, still > 120, still - dt <= 120, walked > 0.5 * lap { settle(false) } // a long stop: asks once
    }

    override func resume() {
        base = count; fresh(); minRatio = 0; refused = true; mark = odo; hasPoint = false; zt = 0; zx = 0; zy = 0
        redo = true; aligned = true
    }

    override func plus() {
        guard !done else { return }
        if pending > 0 { return yes() }
        count += 1
        if f - Double(base) * fullTurn > .pi { next(); confirmed() }
        refused = false; snooze = -1e9; emit(.plus)
    }

    override func undo() {
        if pending > 0 { return no() }
        guard count > 0 else { return }
        count -= 1
        if f - Double(base) * fullTurn < 120 * degree, base > 0 { back(); refused = true }
        emit(.undo)
    }

    /// A count carried over from before: the next round is placed by the first fix and asked about.
    func carry(_ rounds: Int) {
        count = min(max(rounds, 0), WaqarUmrahProgress.rounds); base = count; f = Double(base) * fullTurn; a = f; resume()
    }
}

/// The sa'i: a turn at the end, enough steps for the Mas'a, and the place near that end. A lap counts
/// alone only when good fixes reached within 9 m of the hill, the steps cover most of the Mas'a and the
/// pilgrim turned and walked back 8 m.
final class WaqarSaiCounter: WaqarRoundCounter {
    private let length: Double
    private var s = 0.0, has = false, acc = 10.0, odo = 0.0, leg = 0.0, prev = 0.0, still = 0.0
    private var win: [(step: Double, turn: Double)] = []
    private var snooze = -99.0, gap = 0.0, peak = -1e9, peakAcc = 99.0
    private var turnAt: Double?
    private var redo = false

    init(length: Double = WaqarHaram.saiLength) { self.length = length }

    /// Odd laps walk to Marwa.
    var toMarwa: Bool { total % 2 == 0 }
    private var dist: Double { odo - leg }
    override var progress: Double { clamp(dist / length, 0, 1) }
    override var checking: Bool { pending == 0 && !done && turnAt != nil && dist > 0.6 * length }

    private func reset() { peak = -1e9; peakAcc = 99; turnAt = nil }
    private func along() -> Double { toMarwa ? s : length - s }

    override fileprivate func next() { prev = leg; leg = turnAt ?? odo; reset(); win.removeAll() }
    override fileprivate func back() { leg = prev; reset(); win.removeAll(); snooze = odo }
    override fileprivate func confirmed() { snooze = -99 }

    override func update(dt: Double, reading q: WaqarUmrahReading) {
        guard !done, mode != .manual else { return }
        odo += q.step; still = q.step > 0 ? 0 : still + dt; gap += dt
        if q.step > 0, motion {
            win.append((q.step, q.turn))
            var sum = 0.0, tot = 0.0
            for i in win.indices.reversed() {
                sum += win[i].step; tot += win[i].turn
                if sum > 15 { win.removeFirst(i); break }
            }
            if abs(tot) > 130 * degree, turnAt == nil { turnAt = odo }
        }
        if let fix = q.fix, abs(fix.y) <= WaqarHaram.masaaSlack, fix.x >= -WaqarHaram.masaaSlack, fix.x <= length + WaqarHaram.masaaSlack {
            let tau = clamp(fix.accuracy * 0.6, 2.5, 15)
            let g = 1 - exp(-min(gap, 30) / tau)
            gap = 0
            s = has ? s + g * (fix.x - s) : fix.x
            if redo { redo = false; leg = odo - clamp(along(), 0, length) }
            has = true; acc += 0.2 * (fix.accuracy - acc)
            let at = along()
            if at > peak { peak = at; peakAcc = acc }
            // Without motion readings the turn is seen in the fixes: past the end and 10 m back.
            if !motion, turnAt == nil, peak >= length - 20, at <= peak - 10 { turnAt = odo }
        }
        let since0 = odo - snooze
        if total >= WaqarUmrahProgress.rounds || (since0 < 25 && !(still > 20 && (since0 > 3 || (still > 60 && still - dt <= 60)))) { return }
        let good = acc <= 9 && gap < 10
        let short = good && peak < length - 22 // good fixes say the end was not reached yet
        if let turned = turnAt {
            let since = odo - turned
            if dist < 0.6 * length || short {
                if since > 8 { turnAt = nil; win.removeAll() }
            } else if good, peakAcc <= 9, peak >= length - 9, dist >= 0.82 * length, !refused {
                if along() <= peak - 8 { return settle(true) }
            } else if since > 8 { return settle(false) }
        }
        if dist >= (short ? 1.5 : good ? 1.35 : 1.14) * length { return settle(false) }
        if total == 6, still > 20, dist >= (still > 45 ? 0.5 : 0.8) * length, !short { settle(false) }
    }

    override func resume() { reset(); win.removeAll(); refused = true; has = false; redo = true }

    override func plus() {
        guard !done else { return }
        if pending > 0 { return yes() }
        count += 1
        if dist > 0.5 * length { next() }
        refused = false; emit(.plus)
    }

    override func undo() {
        if pending > 0 { return no() }
        guard count > 0 else { return }
        count -= 1
        if dist < 0.35 * length { back(); refused = true }
        emit(.undo)
    }

    /// A count carried over from before: the next lap is placed by the first fix and asked about.
    func carry(_ rounds: Int) { count = min(max(rounds, 0), WaqarUmrahProgress.rounds); leg = odo; resume() }
}

/// Turns the pedometer's bursts and the gyroscope's turns into the engine's ticks. The turn is kept only
/// while walking, as in the mockup: a phone turned in the hand while standing is not a turn around the Kaaba.
struct WaqarMotionFeed {
    var walkingFor = 2.5
    private var metres = 0.0, turn = 0.0, walkingUntil = -1.0, pace = 1.0

    init() {}

    /// `walked` metres reported at `now` seconds; `speed` in m/s when the phone knows it.
    mutating func steps(_ walked: Double, now: Double, speed: Double? = nil) {
        guard walked > 0 else { return }
        metres += walked; walkingUntil = now + walkingFor
        if let speed, (0.2...3).contains(speed) { pace = speed }
    }

    mutating func turned(_ radians: Double) { turn += radians }

    /// The step metres and the turn for the tick that ends at `now`.
    mutating func take(now: Double, dt: Double) -> (step: Double, turn: Double) {
        let walking = now <= walkingUntil || metres > 0
        let step = walking ? max(min(metres, max(pace * dt, metres / 4)), 0.01) : 0
        metres = max(0, metres - step)
        let t = walking ? turn : 0
        turn = 0
        return (step, t)
    }
}
