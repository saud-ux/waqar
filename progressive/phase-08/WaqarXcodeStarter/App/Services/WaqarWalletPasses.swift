import Foundation
import WaqarPresentationCore
import WaqarWords

/// D187 (owner, 2026-12-06: «كلهم رابط وبالتطبيق»): the seven adhkar cards for Apple Wallet.
///
/// The signed passes live on the cards page (waqarapp.com, built by
/// docs/wallet/build_passes.py), and the app downloads them from there when the person taps
/// «Add to Apple Wallet». So the page and the app always offer the same cards, and a corrected card
/// reaches both without an app update. The requests carry nothing about the person.
///
/// Passes and card pictures are kept in Caches, so the screen shows at once on the next visit and
/// can tell which cards are already in Wallet.
struct WaqarWalletCard: Identifiable, Equatable {
    let id: String
    let name: String
    /// When the dhikr is said, under the name of an opened card.
    let when: String
    let color: UInt32
    /// D243: the name or «متى» came from the control panel, so it shows as written (not through tr()).
    var ownersName = false
    var ownersWhen = false

    var shownName: String { ownersName ? name : tr(name) }
    var shownWhen: String { ownersWhen ? when : tr(when) }
}

enum WaqarWalletPasses {
    static let site = URL(string: "https://waqarapp.com")!

    /// In the order Wallet stacks them, with the colours of the approved cards.
    static let cards: [WaqarWalletCard] = [
        .init(id: "kursi", name: "آية الكرسي", when: "دبر كل صلاة وعند النوم", color: 0x014558),
        .init(id: "morning", name: "أذكار الصباح", when: "أول النهار", color: 0xB13D14),
        .init(id: "evening", name: "أذكار المساء", when: "آخر النهار", color: 0x301935),
        .init(id: "travel", name: "دعاء السفر", when: "إذا ركبت للسفر", color: 0x0A5D4D),
        .init(id: "sleep", name: "دعاء النوم", when: "قبل النوم وبعد الاستيقاظ", color: 0x640032),
        .init(id: "home", name: "دعاء الخروج", when: "إذا خرجت من البيت", color: 0x555D8E),
        .init(id: "qadr", name: "دعاء ليلة القدر", when: "في العشر الأواخر من رمضان", color: 0xAF8A15),
    ]

    static func card(_ id: String) -> WaqarWalletCard? { cards.first { $0.id == id } }

    /// «الحين»: the card for this moment, by the same windows as the Lock Screen adhkar (D185), and
    /// the line above the stack. After a prayer, and between Dhuhr and Asr, it is Ayat al-Kursi.
    static func suggestion(for section: WaqarLockAdhkarSection?) -> (card: WaqarWalletCard, line: String) {
        switch section {
        case .morning: return (cards[1], "وقت أذكار الصباح")
        case .evening: return (cards[2], "وقت أذكار المساء")
        case .sleep: return (cards[4], "قبل النوم: دعاء النوم")
        case .afterPrayer: return (cards[0], "بعد الصلاة: آية الكرسي")
        case nil: return (cards[0], "آية الكرسي دبر كل صلاة")
        }
    }

    static func passURL(_ card: WaqarWalletCard) -> URL {
        site.appendingPathComponent("cards").appendingPathComponent(card.id + ".pkpass")
    }

    static func previewURL(_ card: WaqarWalletCard) -> URL {
        site.appendingPathComponent("cards").appendingPathComponent(card.id + ".webp")
    }

    /// A reply is a pass only if it came back whole and looks like a zip; PassKit checks the rest.
    static func isPassData(_ data: Data, status: Int) -> Bool {
        status == 200 && data.count > 4 && data.prefix(2) == Data([0x50, 0x4B])
    }

    // MARK: - Cache

    static var folder: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("WalletPasses", isDirectory: true)
    }
    static func passFile(_ card: WaqarWalletCard) -> URL { folder.appendingPathComponent(card.id + ".pkpass") }
    static func pictureFile(_ card: WaqarWalletCard) -> URL { folder.appendingPathComponent(card.id + ".webp") }

    /// The pass files downloaded before, to ask Wallet which cards it already holds.
    static func cachedPasses() -> [(card: WaqarWalletCard, data: Data)] {
        cards.compactMap { card in (try? Data(contentsOf: passFile(card))).map { (card, $0) } }
    }

    // MARK: - Network

    enum Failure: Error { case download }

    /// The signed pass files, in the order asked, kept in Caches. Throws if any one cannot be fetched.
    static func download(_ cards: [WaqarWalletCard], session: URLSession = .shared) async throws -> [Data] {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var out: [Data] = []
        for card in cards {
            let request = URLRequest(url: passURL(card), cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 20)
            guard let (data, response) = try? await session.data(for: request),
                  isPassData(data, status: (response as? HTTPURLResponse)?.statusCode ?? 0) else { throw Failure.download }
            try? data.write(to: passFile(card), options: .atomic)
            out.append(data)
        }
        return out
    }

    /// The card's picture: the copy on the phone first, then a fresh one when it has changed.
    static func pictures(session: URLSession = .shared, onEach: @escaping @MainActor (String, Data) -> Void) async {
        for card in cards {
            if let data = try? Data(contentsOf: pictureFile(card)) { await onEach(card.id, data) }
        }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for card in cards {
            let request = URLRequest(url: previewURL(card), cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 20)
            guard let (data, response) = try? await session.data(for: request),
                  (response as? HTTPURLResponse)?.statusCode == 200, !data.isEmpty,
                  data != (try? Data(contentsOf: pictureFile(card))) else { continue }
            try? data.write(to: pictureFile(card), options: .atomic)
            await onEach(card.id, data)
        }
    }
}
