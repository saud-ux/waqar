import Foundation

/// What the pilgrim should feel after a change: one buzz for a round, a question, the end of the seven.
enum WaqarUmrahCue { case round, ask, seven, lateStart, atSafa }

/// The Umrah screen's logic without the phone's sensors (D228): the saved progress, the round counter of
/// the step being walked, and every action of the approved mockup. `WaqarUmrahLive` feeds it ticks from
/// the location and motion. The same class as Android's `UmrahRun` (android/core/.../Umrah.kt).
final class WaqarUmrahRun {
    private(set) var progress: WaqarUmrahProgress
    /// The counter of the tawaf or the sa'i while it is being walked.
    private(set) var counter: WaqarRoundCounter?
    /// «بدأت بعد خط الحجر الأسود»: shown until «تمام» or the round count moves.
    private(set) var lateStart = false
    private(set) var cue: WaqarUmrahCue?
    private(set) var cueSerial = 0
    /// Changes with every change of state.
    private(set) var version = 0
    private let save: (WaqarUmrahProgress) -> Void
    private var atSafaSaid = false

    /// False when the phone gives no steps or turns: then the counter only asks.
    var motion = true { didSet { counter?.motion = motion } }

    init(_ saved: WaqarUmrahProgress, save: @escaping (WaqarUmrahProgress) -> Void = { _ in }) {
        progress = saved
        self.save = save
        restore()
    }

    /// A counter for the saved step; a count carried over asks about its next round.
    private func restore() {
        let made: WaqarRoundCounter?
        if !progress.isCounting || progress.roundsComplete {
            made = nil
        } else if progress.step == .tawaf {
            let tawaf = WaqarTawafCounter(); tawaf.carry(progress.tawafRounds); made = tawaf
        } else {
            let sai = WaqarSaiCounter(); sai.carry(progress.saiRounds); made = sai
        }
        counter = made
        if let made { attach(made) }
    }

    private func attach(_ c: WaqarRoundCounter) {
        c.mode = progress.mode
        c.motion = motion
        c.onEvent = { [weak self, weak c] event in
            guard let self, let c else { return }
            self.onEvent(c, event)
        }
    }

    private func onEvent(_ c: WaqarRoundCounter, _ event: WaqarRoundEvent) {
        switch event {
        case .auto, .yes, .plus: lateStart = false; say(c.done ? .seven : .round)
        case .ask: lateStart = false; say(.ask)
        case .lateStart: lateStart = true; say(.lateStart)
        case .no, .undo: break
        }
        var next = progress
        next.setRounds(c.count)
        set(next)
    }

    private func say(_ what: WaqarUmrahCue) { cue = what; cueSerial += 1 }

    private func set(_ next: WaqarUmrahProgress) {
        if next.step != progress.step || next.finished != progress.finished { lateStart = false }
        if next != progress { progress = next; save(next) }
        version += 1
    }

    /// The location and motion are wanted: a counted step that is not complete, or the walk to Safa.
    var wantsSensors: Bool {
        progress.mode != .manual && ((counter.map { !$0.done } ?? false) || (progress.step == .prayer && progress.toSafa))
    }

    /// The fixes go in the sa'i's frame (metres from Safa) rather than the tawaf's.
    var saiFrame: Bool { progress.step != .tawaf }
    var automatic: Bool { progress.mode != .manual }
    var asking: Bool { (counter?.pending ?? 0) > 0 }

    // MARK: - The mockup's buttons

    /// «ابدأ العمرة»
    func start(_ mode: WaqarCountMode) {
        counter = nil
        var next = progress
        next.startTawaf(mode: mode)
        set(next)
        let tawaf = WaqarTawafCounter()
        attach(tawaf)
        counter = tawaf
    }

    func tick(dt: Double, reading: WaqarUmrahReading) {
        if let c = counter, automatic, !c.done { c.update(dt: dt, reading: reading) }
        if progress.step == .prayer, progress.toSafa, !atSafaSaid, let fix = reading.fix,
           fix.accuracy <= 25, (-40.0...30.0).contains(fix.x), abs(fix.y) <= 40 {
            // Near Safa with a good fix: one buzz, so the question already on the screen is seen.
            atSafaSaid = true; say(.atSafa); version += 1
        }
    }

    func yes() { counter?.yes() }
    func no() { counter?.no() }
    /// «+1», or the big card in «أعدّ بنفسي».
    func plus() { counter?.plus() }

    /// «تراجع»: a question first, then a round.
    func undo() {
        if let c = counter { c.undo(); return }
        if progress.roundsComplete {
            var next = progress
            next.setRounds(WaqarUmrahProgress.rounds - 1)
            set(next)
            restore()
        }
    }

    /// «طريقة العدّ»
    func choose(_ mode: WaqarCountMode) {
        let was = progress.mode
        guard mode != was else { return }
        var next = progress
        next.mode = mode
        set(next)
        if let c = counter {
            c.mode = mode
            if was == .manual, !c.done { c.resume() }
        }
    }

    /// «تمام» under the late-start warning.
    func dismissLate() { lateStart = false; version += 1 }

    /// The seven are done and their moment has passed.
    func completeStep() {
        guard progress.roundsComplete else { return }
        counter = nil
        var next = progress
        next.completeStep()
        set(next)
    }

    /// «امشِ إلى الصفا»
    func walkToSafa() {
        atSafaSaid = false
        var next = progress
        next.walkToSafa()
        set(next)
    }

    /// «نعم، ابدأ» at Safa.
    func startSai() {
        counter = nil
        var next = progress
        next.startSai()
        set(next)
        let sai = WaqarSaiCounter()
        attach(sai)
        counter = sai
    }

    /// The trimming done: the Umrah is complete.
    func trim() {
        counter = nil
        var next = progress
        next.finish()
        set(next)
    }

    /// «عمرة جديدة», or «ابدأ من جديد».
    func newUmrah() {
        counter = nil
        set(WaqarUmrahProgress(step: .ihram, mode: progress.mode))
    }

    /// A tap on a step marker: the rounds stay, and a counted step asks about its next round.
    func jump(to step: WaqarUmrahProgress.Step) {
        counter = nil
        var next = progress
        next.jump(to: step)
        set(next)
        restore()
    }

    /// The round being walked, 1…7 (7 when done).
    var round: Int {
        if let c = counter { return c.done ? WaqarUmrahProgress.rounds : c.count + 1 }
        return progress.currentRound ?? WaqarUmrahProgress.rounds
    }
}
