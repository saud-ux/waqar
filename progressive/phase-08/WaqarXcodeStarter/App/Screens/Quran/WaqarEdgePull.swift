import CoreGraphics
import Foundation

/// One screenful of a mushaf page (D212): the page, and the number its first word has on the page. A page fits one
/// screen; with a larger text it takes more than one.
struct WaqarLeaf: Hashable {
    let page: Int
    var start: Int = 0
}

/// Turning the mushaf's pages (owner, 2027-01-01, D296, in place of D211): the page follows the finger one to one and
/// the system's own paging turns it, with an empty space between two pages and no shadow or curl. A tap on an edge
/// still turns one page.
enum WaqarEdgePull {
    /// How wide the tap area at each edge is.
    static let edgeWidth: CGFloat = 44
    /// The space between two pages while they move.
    static let gap: CGFloat = 32

    /// Where a page's number stands: an odd page has it on the right and an even page on the left.
    static func isNumberOnTheRight(page: Int) -> Bool { !page.isMultiple(of: 2) }
}
