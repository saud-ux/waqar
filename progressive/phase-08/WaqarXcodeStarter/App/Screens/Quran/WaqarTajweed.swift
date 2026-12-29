import SwiftUI
import WaqarWords

/// The tajweed button, file 104 option ٣ (owner, 2026-12-23): a small button of coloured dots beside the bookmark
/// in the reader's bar. One tap turns the tajweed colours on, one more turns them off. The page under
/// it follows the look (D256); the four dots and the green ring are the same in every look.
///
/// The button is hidden unless the control panel's own key `tajweed_button` is a JSON true. The colours are
/// `WaqarTajweedColours` (D273). The 1421 print has one glyph for a whole word, so while the colours are on the page is
/// the Hafs one. Android's `Tajweed.kt` is the same.
enum WaqarTajweed {
    /// A row of its own in `app_config` (not inside `features`, where missing means on): missing or anything but
    /// `true` keeps the button hidden.
    static let panelKey = "tajweed_button"
    /// The person's choice, kept on the phone; Android keeps it under the same name.
    static let storageKey = "waqar.reader.tajweed"

    static func isOffered(_ config: WaqarAppConfig) -> Bool {
        WaqarRemoteConfig.flag(config.value(panelKey)) == true
    }
}

/// The 38-point circle of four dots (red, green, blue, orange), green-filled while the colours are on.
struct WaqarTajweedButton: View {
    let isOn: Bool
    let action: () -> Void
    @Environment(\.waqarReaderInk) private var ink

    private static let dots: [UInt32] = [0xD7262C, 0x14964A, 0x1B9AD8, 0xEB7A12]
    private static let green = Color(hex: 0x2F8F5B)

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(isOn ? ink[\.tajweedOn] : Color.clear)
                if isOn { Circle().strokeBorder(Self.green, lineWidth: 1.6) }
                VStack(spacing: 3) {
                    HStack(spacing: 3) { dot(0); dot(1) }
                    HStack(spacing: 3) { dot(2); dot(3) }
                }
            }
            .frame(width: 38, height: 38)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .animation(.easeInOut(duration: 0.3), value: isOn)
        }
        .buttonStyle(WaqarTajweedPress())
        .accessibilityLabel(tr("ألوان التجويد"))
        .accessibilityValue(progress != nil ? tr("جارٍ التحميل…") : "")
        .accessibilityAddTraits(isOn ? [.isToggle, .isSelected] : [.isToggle])
    }

    private func dot(_ index: Int) -> some View {
        Circle().fill(Color(hex: Self.dots[index])).frame(width: 7, height: 7)
    }
}

/// The button itself goes in a little under the finger.
private struct WaqarTajweedPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.9 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// «ألوان التجويد مفعّلة» / «عاد المصحف العادي» for a moment above the capsule: dark ink on the cream page, and the
/// look's own raised tone on the dark pages (D256).
struct WaqarTajweedToast: View {
    let text: String
    @Environment(\.waqarReaderInk) private var ink

    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(ink[\.toastText])
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(ink[\.toast], in: Capsule())
            .shadow(color: Color(hex: 0x4B3620).opacity(0.2), radius: 10, y: 6)
            .allowsHitTesting(false)
            .accessibilityIdentifier("reader.tajweedToast")
    }
}
