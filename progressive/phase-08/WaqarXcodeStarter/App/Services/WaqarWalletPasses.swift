import Foundation

/// D187 (owner, 2026-12-06: «كلهم رابط وبالتطبيق»): the seven adhkar cards for Apple Wallet.
///
/// The signed passes live on the cards page (waqar-cards.vercel.app, built by
/// docs/wallet/build_passes.py), and the app downloads them from there when the person taps
/// «أضف إلى Apple Wallet». So the page and the app always offer the same cards, and a corrected card
/// reaches both without an app update. The request carries nothing about the person.
struct WaqarWalletCard: Identifiable, Equatable {
    let id: String
    let name: String
    let color: UInt32
}

enum WaqarWalletPasses {
    static let site = URL(string: "https://waqar-cards.vercel.app")!

    /// In the order Wallet stacks them, with the colours of the approved cards.
    static let cards: [WaqarWalletCard] = [
        .init(id: "kursi", name: "آية الكرسي", color: 0x014558),
        .init(id: "morning", name: "أذكار الصباح", color: 0xB13D14),
        .init(id: "evening", name: "أذكار المساء", color: 0x301935),
        .init(id: "travel", name: "دعاء السفر", color: 0x0A5D4D),
        .init(id: "sleep", name: "دعاء النوم", color: 0x640032),
        .init(id: "home", name: "دعاء الخروج", color: 0x555D8E),
        .init(id: "qadr", name: "دعاء ليلة القدر", color: 0xAF8A15),
    ]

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

    enum Failure: Error { case download }

    /// The signed pass files, in the order asked. Throws if any one cannot be fetched.
    static func download(_ cards: [WaqarWalletCard], session: URLSession = .shared) async throws -> [Data] {
        var out: [Data] = []
        for card in cards {
            let request = URLRequest(url: passURL(card), cachePolicy: .reloadRevalidatingCacheData, timeoutInterval: 20)
            guard let (data, response) = try? await session.data(for: request),
                  isPassData(data, status: (response as? HTTPURLResponse)?.statusCode ?? 0) else { throw Failure.download }
            out.append(data)
        }
        return out
    }
}
