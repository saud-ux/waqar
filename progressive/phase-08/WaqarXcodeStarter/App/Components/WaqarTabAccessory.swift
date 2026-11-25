import SwiftUI
import WaqarPresentationCore

/// The shared recitation player above the tab bar (owner, 2026-11-19, D78): on iOS 26.1 and later
/// it is the system tab bar accessory, a glass capsule the system keeps clear of every page's
/// content, and the tab bar shrinks while a page scrolls down (the player then sits inline beside
/// it). Earlier systems keep each page's own listening bar.
enum WaqarTabAccessory {
    static var isAvailable: Bool {
        if #available(iOS 26.1, *) { return true }
        return false
    }
}

struct WaqarTabBarPlayer: ViewModifier {
    @EnvironmentObject private var listening: WaqarListening
    @EnvironmentObject private var router: WaqarRouter
    let open: () -> Void

    /// D112: on the adhkar tab, with nothing playing, the accessory is «مشاركة» for the dhikr on
    /// screen: beside the shrunk tab bar, or above it when the bar is full. The player wins the slot.
    private var shareItem: WaqarShareItem? {
        router.tab == .adhkar && listening.currentTrack == nil ? router.adhkarShareItem : nil
    }

    func body(content: Content) -> some View {
        if #available(iOS 26.1, *) {
            content
                .tabViewBottomAccessory(isEnabled: listening.currentTrack != nil || shareItem != nil) {
                    if let item = shareItem {
                        WaqarAccessoryShare { router.openShare(.dhikr, pinned: item) }
                    } else {
                        WaqarAccessoryPlayer(open: open)
                    }
                }
                .tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content
        }
    }
}

@available(iOS 26.1, *)
private struct WaqarAccessoryShare: View {
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    let open: () -> Void

    var body: some View {
        Button(action: open) {
            Label(placement == .inline ? "مشاركة" : "شارك هذا الذكر", systemImage: "square.and.arrow.up")
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("يفتح بطاقات للمشاركة والذكر جاهز فيها")
        .accessibilityIdentifier("adhkar.share.accessory")
    }
}

@available(iOS 26.1, *)
private struct WaqarAccessoryPlayer: View {
    @EnvironmentObject private var listening: WaqarListening
    @EnvironmentObject private var library: WaqarQuranLibrary
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement
    let open: () -> Void

    var body: some View {
        if let track = listening.currentTrack {
            let inline = placement == .inline
            HStack(spacing: 10) {
                Button(action: open) {
                    HStack(spacing: 10) {
                        WaqarReciterPhoto(key: track.reciterKey, size: inline ? 26 : 34)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(surahName(track.surahNumber))
                                .font(.subheadline.weight(.bold))
                                .lineLimit(1)
                            if !inline {
                                Text(WaqarAudioStorage.reciterName(track.reciterKey))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        Spacer(minLength: 4)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("يفتح شاشة التشغيل الكاملة")
                .accessibilityIdentifier("recitation.accessory.open")
                Button { listening.togglePause() } label: {
                    Image(systemName: listening.isPlaying ? "pause.fill" : "play.fill")
                        .font(.body.weight(.semibold))
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(listening.isPlaying ? "إيقاف مؤقت" : "متابعة")
                if !inline {
                    Button { listening.player.stop() } label: {
                        Image(systemName: "xmark")
                            .font(.footnote.weight(.semibold))
                            .frame(width: 32, height: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("إيقاف التلاوة")
                }
            }
            .padding(.horizontal, 12)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("recitation.accessory")
        }
    }

    private func surahName(_ number: Int) -> String {
        let name = RecitationsView.plain(library.surah(number)?.nameArabic ?? "")
        return name.isEmpty ? "السورة " + WaqarArabic.digits(number) : "سورة " + name
    }
}
