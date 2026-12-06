import XCTest

/// D186: the list of backgrounds the owner adds on the feedback page, as the app reads it.
final class RemoteBackgroundsTests: XCTestCase {
    private let sample = """
    [{"id":"7f1c","name":"الحرم فجرًا","path":"bg-mx1-ab12.jpg","kind":"waqar","rights_confirmed":true},
     {"id":"8a2d","name":"صحراء","path":"bg-mx2-cd34.jpg","rights_confirmed":false},
     {"id":"bad1","name":"خارج الحاوية","path":"../list.json","kind":"photos","rights_confirmed":true}]
    """

    func testDecodeKeepsOnlySafePaths() {
        let list = WaqarRemoteBackgrounds.decode(Data(sample.utf8))
        XCTAssertEqual(list.map(\.id), ["7f1c", "8a2d"], "a path that leaves the folder is dropped")
        XCTAssertEqual(list.first?.rightsConfirmed, true)
        XCTAssertEqual(list.map(\.kind), ["waqar", nil], "the section is read, and a row without one still decodes")
    }

    func testBadReplyGivesNothing() {
        XCTAssertTrue(WaqarRemoteBackgrounds.decode(Data("{\"message\":\"nope\"}".utf8)).isEmpty)
    }

    func testPhotoStaysInsideItsFolder() {
        let list = WaqarRemoteBackgrounds.decode(Data(sample.utf8))
        let file = WaqarRemoteBackgrounds.file(for: list[0])
        XCTAssertEqual(file.deletingLastPathComponent().lastPathComponent, "ShareBackgrounds")
        XCTAssertEqual(WaqarRemoteBackgrounds.photoURL(list[0].path)?.absoluteString,
                       "https://oirphxkoynjmqwaloexa.supabase.co/storage/v1/object/public/share-backgrounds/bg-mx1-ab12.jpg")
    }
}
