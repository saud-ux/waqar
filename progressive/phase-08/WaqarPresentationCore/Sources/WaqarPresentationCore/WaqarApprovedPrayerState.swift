import Foundation

/// Shared, deterministic state machine for the approved additional (17th) prayer widget.
/// Existing sixteen widget kinds are NEVER redefined or mutated by this policy.
public enum WaqarApprovedPrayerState: Equatable, Sendable {
    case unavailable
    case upcoming(WaqarPrayerWidgetTime)
    case entered(WaqarPrayerWidgetTime, next: WaqarPrayerWidgetTime?)
    case confirmed(WaqarPrayerWidgetTime, next: WaqarPrayerWidgetTime?)
}

public enum WaqarApprovedPrayerPolicy {
    public static let confirmationWindow: TimeInterval = 30 * 60

    public static func state(in snapshot: WaqarWidgetSnapshot?, at now: Date) -> WaqarApprovedPrayerState {
        guard let snapshot,
              let day = WaqarWidgetTimeline.today(in: snapshot, at: now) else { return .unavailable }
        let next = WaqarWidgetTimeline.nextPrayer(in: snapshot, at: now)
        let entered = day.prayers.filter { $0.time <= now }.max { $0.time < $1.time }
        if let entered {
            let elapsed = now.timeIntervalSince(entered.time)
            // Both the unconfirmed action and the ✓ confirmation are relevant only
            // in the 30 minutes after that prayer enters. Later, the widget returns
            // to the NEXT prayer (never implying this prayer was performed).
            if elapsed >= 0, elapsed < confirmationWindow {
                let performed = WaqarWidgetTimeline.performedToday(in: snapshot, at: now) ?? []
                if performed.contains(entered.name) {
                    return .confirmed(entered, next: next)
                }
                return .entered(entered, next: next)
            }
        }
        return next.map { .upcoming($0) } ?? .unavailable
    }
}

/// The extension cannot edit the app's private Application Support store. It writes a DURABLE
/// pending confirmation to the App Group and updates the displayed App Group snapshot. When the
/// app next activates, WaqarSession commits the receipt into its authoritative local-state actor.
/// Pending receipts remain queued if the app is unavailable or committing fails.
public struct WaqarWidgetPrayerReceipt: Codable, Equatable, Hashable, Sendable {
    public let prayerName: String
    public let localDay: String
    public let confirmedAt: Date
    public let timeZoneIdentifier: String

    public init(prayerName: String, localDay: String, confirmedAt: Date,
                timeZoneIdentifier: String) {
        self.prayerName = prayerName
        self.localDay = localDay
        self.confirmedAt = confirmedAt
        self.timeZoneIdentifier = timeZoneIdentifier
    }
}

public enum WaqarWidgetPrayerActions {
    public static let pendingKey = "waqar.widget.prayerConfirmations.pending.v1"
    private static let approvedNames: Set<String> = ["الفجر", "الظهر", "العصر", "المغرب", "العشاء"]

    public static func pending(from defaults: UserDefaults?) -> [WaqarWidgetPrayerReceipt] {
        guard let data = defaults?.data(forKey: pendingKey),
              let records = try? JSONDecoder().decode([WaqarWidgetPrayerReceipt].self, from: data)
        else { return [] }
        return records
    }

    /// A genuine button press only. Reject unknown prayer, wrong local day, a future adhan,
    /// a stale/out-of-window tap or a missing real schedule. Retries are idempotent.
    @discardableResult
    public static func confirm(prayerName: String, localDay: String, now: Date,
                               defaults: UserDefaults?) -> Bool {
        guard let defaults,
              approvedNames.contains(prayerName),
              var snapshot = WaqarWidgetStorage.load(from: defaults),
              let zone = WaqarWidgetTimeline.timeZone(of: snapshot),
              localDay == WaqarWidgetTimeline.dayString(now, timeZone: zone),
              let today = WaqarWidgetTimeline.today(in: snapshot, at: now),
              let prayer = today.prayers.first(where: { $0.name == prayerName })
        else { return false }
        let elapsed = now.timeIntervalSince(prayer.time)
        guard elapsed >= 0, elapsed < WaqarApprovedPrayerPolicy.confirmationWindow else { return false }

        if snapshot.performedLocalDay == localDay,
           snapshot.performedPrayerNames?.contains(prayerName) == true { return true }

        let receipt = WaqarWidgetPrayerReceipt(prayerName: prayerName, localDay: localDay,
                                               confirmedAt: now, timeZoneIdentifier: zone.identifier)
        var records = pending(from: defaults)
        if !records.contains(where: { $0.prayerName == prayerName && $0.localDay == localDay &&
                                     $0.timeZoneIdentifier == zone.identifier }) {
            records.append(receipt)
            guard let data = try? JSONEncoder().encode(records) else { return false }
            defaults.set(data, forKey: pendingKey)
        }
        let markedBefore = snapshot.performedLocalDay == localDay ? (snapshot.performedPrayerNames ?? []) : []
        snapshot.performedLocalDay = localDay
        var marked = Set(markedBefore)
        marked.insert(prayerName)
        snapshot.performedPrayerNames = Array(marked).sorted()
        snapshot.savedAt = now
        return WaqarWidgetStorage.save(snapshot, to: defaults)
    }

    /// Remove only successfully committed records; never drop a failed confirmation.
    public static func acknowledge(_ committed: [WaqarWidgetPrayerReceipt],
                                   from defaults: UserDefaults?) {
        guard let defaults, !committed.isEmpty else { return }
        let done = Set(committed)
        let rest = pending(from: defaults).filter { !done.contains($0) }
        guard let data = try? JSONEncoder().encode(rest) else { return }
        defaults.set(data, forKey: pendingKey)
    }

    /// Explicit in-app undo wins over any still-pending widget action for that prayer and day.
    public static func cancel(prayerName: String, localDay: String, from defaults: UserDefaults?) {
        guard let defaults else { return }
        let rest = pending(from: defaults).filter {
            !($0.prayerName == prayerName && $0.localDay == localDay)
        }
        guard let data = try? JSONEncoder().encode(rest) else { return }
        defaults.set(data, forKey: pendingKey)
    }
}
