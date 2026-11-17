import Foundation

/// Where the pilgrim is in the Umrah (D61): the current step and the confirmed rounds of the tawaf
/// and the sa'i. Every change comes from the user's own tap; nothing is counted from location or
/// motion. A value type with a compact text form, so `@AppStorage` keeps it across launches.
struct WaqarUmrahProgress: Equatable, RawRepresentable {
    enum Step: Int, CaseIterable, Identifiable {
        case ihram, tawaf, prayer, sai, trim

        var id: Int { rawValue }

        /// Short name under the step marker.
        var shortName: String {
            switch self {
            case .ihram: return "الإحرام"
            case .tawaf: return "الطواف"
            case .prayer: return "الركعتان"
            case .sai: return "السعي"
            case .trim: return "التقصير"
            }
        }

        var fullName: String {
            switch self {
            case .ihram: return "الإحرام والنية"
            case .tawaf: return "الطواف"
            case .prayer: return "ركعتان خلف المقام"
            case .sai: return "السعي"
            case .trim: return "الحلق أو التقصير"
            }
        }

        var isCounted: Bool { self == .tawaf || self == .sai }
    }

    static let storageKey = "waqar.umrah.progress.v1"
    /// Seven rounds for the tawaf and seven for the sa'i.
    static let rounds = 7

    private(set) var step: Step = .ihram
    private(set) var tawafRounds = 0
    private(set) var saiRounds = 0
    private(set) var finished = false

    init() {}

    init(step: Step, tawafRounds: Int = 0, saiRounds: Int = 0, finished: Bool = false) {
        self.step = step
        self.tawafRounds = min(max(tawafRounds, 0), Self.rounds)
        self.saiRounds = min(max(saiRounds, 0), Self.rounds)
        self.finished = finished
    }

    // MARK: - Storage ("step,tawaf,sai,finished")

    init?(rawValue: String) {
        let parts = rawValue.split(separator: ",").map { Int($0) }
        guard parts.count == 4,
              let stepValue = parts[0], let step = Step(rawValue: stepValue),
              let tawaf = parts[1], (0...Self.rounds).contains(tawaf),
              let sai = parts[2], (0...Self.rounds).contains(sai),
              let done = parts[3], (0...1).contains(done) else { return nil }
        self.step = step
        self.tawafRounds = tawaf
        self.saiRounds = sai
        self.finished = done == 1
    }

    var rawValue: String { "\(step.rawValue),\(tawafRounds),\(saiRounds),\(finished ? 1 : 0)" }

    // MARK: - Reading

    /// Confirmed rounds of the current step; nil for the steps that are not counted.
    var completedRounds: Int? {
        switch step {
        case .tawaf: return tawafRounds
        case .sai: return saiRounds
        default: return nil
        }
    }

    /// The round the pilgrim is walking now (1...7); nil when the step is not counted or its seven
    /// rounds are complete.
    var currentRound: Int? {
        guard !finished, let done = completedRounds, done < Self.rounds else { return nil }
        return done + 1
    }

    /// The seven rounds of the current counted step are complete and the next tap moves on.
    var roundsComplete: Bool { !finished && completedRounds == Self.rounds }

    /// Sa'i starts at Safa: the odd rounds walk to Marwa and the even ones back to Safa, so the
    /// seventh ends at Marwa.
    var saiHeadsToMarwa: Bool { saiRounds % 2 == 0 }

    func isDone(_ other: Step) -> Bool { finished || other.rawValue < step.rawValue }

    // MARK: - Changes

    /// The large button: one more round, or the next step, or a new Umrah after the last step.
    mutating func advance() {
        if finished {
            self = WaqarUmrahProgress()
            return
        }
        switch step {
        case .tawaf where tawafRounds < Self.rounds:
            tawafRounds += 1
        case .sai where saiRounds < Self.rounds:
            saiRounds += 1
        case .trim:
            finished = true
        default:
            step = Step(rawValue: step.rawValue + 1) ?? .trim
        }
    }

    /// Takes back the last tap: a round first, then the step itself.
    mutating func undo() {
        if finished {
            finished = false
            return
        }
        switch step {
        case .tawaf where tawafRounds > 0:
            tawafRounds -= 1
        case .sai where saiRounds > 0:
            saiRounds -= 1
        default:
            if let previous = Step(rawValue: step.rawValue - 1) { step = previous }
        }
    }

    /// A tap on a step marker. The confirmed rounds are kept.
    mutating func jump(to target: Step) {
        step = target
        finished = false
    }

    /// False only where `undo()` would change nothing.
    var canUndo: Bool { finished || step != .ihram }
}
