import SwiftUI
import WaqarPresentationCore

/// Live countdown to `target` in Western digits (owner decisions D15, D19), each digit in a cell as
/// wide as the widest digit, so the clock never shifts sideways while it ticks, whatever the face
/// (Noto Kufi Arabic digits are tabular; the system fallback uses `monospacedDigit`).
struct WaqarCountdownText: View {
    let target: Date
    let font: Font

    private static let digits = Array("0123456789")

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
                ForEach(Array(WaqarArabic.countdownClock(seconds).enumerated()), id: \.offset) { _, character in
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
                ForEach(Self.digits, id: \.self) { Text(String($0)).hidden() }
                Text(String(character))
            }
        } else {
            Text(String(character))
        }
    }
}
