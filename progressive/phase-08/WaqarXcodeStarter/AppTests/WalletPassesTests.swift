import WaqarPresentationCore
import XCTest

/// D187: the Wallet cards the app downloads from the cards page.
final class WalletPassesTests: XCTestCase {
    func testSevenCardsInWalletOrder() {
        XCTAssertEqual(WaqarWalletPasses.cards.map(\.id), ["kursi", "morning", "evening", "travel", "sleep", "home", "qadr"])
        XCTAssertEqual(Set(WaqarWalletPasses.cards.map(\.id)).count, 7)
    }

    func testPassAddressesStayOnTheCardsPage() {
        let card = WaqarWalletPasses.cards[3]
        XCTAssertEqual(WaqarWalletPasses.passURL(card).absoluteString, "https://waqar-cards.vercel.app/cards/travel.pkpass")
        XCTAssertEqual(WaqarWalletPasses.previewURL(card).absoluteString, "https://waqar-cards.vercel.app/cards/travel.webp")
    }

    func testOnlyAWholeZipCountsAsAPass() {
        let zip = Data([0x50, 0x4B, 0x03, 0x04, 0x00])
        XCTAssertTrue(WaqarWalletPasses.isPassData(zip, status: 200))
        XCTAssertFalse(WaqarWalletPasses.isPassData(zip, status: 404))
        XCTAssertFalse(WaqarWalletPasses.isPassData(Data("<!DOCTYPE html>".utf8), status: 200), "a page is not a pass")
    }

    func testTheCardForThisMomentFollowsTheLockScreenWindows() {
        XCTAssertEqual(WaqarWalletPasses.suggestion(for: .morning).card.id, "morning")
        XCTAssertEqual(WaqarWalletPasses.suggestion(for: .evening).card.id, "evening")
        XCTAssertEqual(WaqarWalletPasses.suggestion(for: .sleep).card.id, "sleep")
        XCTAssertEqual(WaqarWalletPasses.suggestion(for: .afterPrayer).card.id, "kursi")
        XCTAssertEqual(WaqarWalletPasses.suggestion(for: nil).card.id, "kursi")
    }

    func testEveryCardSaysWhenItIsSaid() {
        XCTAssertTrue(WaqarWalletPasses.cards.allSatisfy { !$0.when.isEmpty && !$0.name.isEmpty })
    }
}
