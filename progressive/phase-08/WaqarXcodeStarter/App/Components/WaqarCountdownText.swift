import SwiftUI
import WaqarPresentationCore

/// Live countdown to `target` as «٠٠:٢٥:١١»: hours, minutes and seconds in two Arabic-Indic digits
/// each (owner, 2026-11-03, D34; replaces the Western digits of D15/D19). Each digit sits in a cell
/// as wide as the widest digit, so the clock never shifts sideways while it ticks.
struct WaqarCountdownText: View {
    let target: Date
    let font: Font
    /// Western digits «01:25:45»: everywhere since the owner's decision of 2026-11-10 (D46).
    var western = true

    private static let digits = Array("٠١٢٣٤٥٦٧٨٩")
    private static let westernDigits = Array("0123456789")

    /// «HH:MM:SS» with Western digits.
    static func westernClock(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return [total / 3600, total / 60 % 60, total % 60].map { $0 < 10 ? "0\($0)" : "\($0)" }.joined(separator: ":")
    }

    /// «HH:MM:SS» with Arabic-Indic digits.
    static func clock(_ seconds: Int) -> String {
        let total = max(0, seconds)
        let parts = [total / 3600, total / 60 % 60, total % 60].map { $0 < 10 ? "0\($0)" : "\($0)" }
        return WaqarArabic.digits(parts.joined(separator: ":"))
    }

    private static let spokenFormatter: DateComponentsFormatter = {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute, .second]
        formatter.unitsStyle = .full
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = WaqarArabic.locale
        formatter.calendar = calendar
        return formatter
    }()

    var body: some View {
        // Ticks fall a whole number of seconds before `target`, so the digits change on the second.
        let start = target.addingTimeInterval(-(max(0, target.timeIntervalSinceNow).rounded(.up) + 1))
        TimelineView(.periodic(from: start, by: 1)) { context in
            let seconds = max(0, Int(target.timeIntervalSince(context.date).rounded()))
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                ForEach(Array((western ? Self.westernClock(seconds) : Self.clock(seconds)).enumerated()), id: \.offset) { _, character in
                    cell(character)
                }
            }
            // Clock digits read left to right even in the RTL layout.
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityElement(children: .ignore)
            .accessibilityValue(Self.spokenFormatter.string(from: TimeInterval(seconds)) ?? "")
        }
        .font(font)
    }

    @ViewBuilder private func cell(_ character: Character) -> some View {
        if character.isNumber {
            ZStack {
                ForEach(western ? Self.westernDigits : Self.digits, id: \.self) { Text(String($0)).hidden() }
                Text(String(character))
            }
        } else {
            Text(String(character))
        }
    }
}
