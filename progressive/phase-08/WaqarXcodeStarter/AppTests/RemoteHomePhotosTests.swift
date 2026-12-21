import XCTest

/// D223: the Home photos the owner chooses on the feedback page, as the app reads them.
final class RemoteHomePhotosTests: XCTestCase {
    private let sample = """
    [{"id":"a","path":"home-mx1-ab12.jpg","look":"light","sky":"#a0b0c0","rights_confirmed":true},
     {"id":"b","path":"home-mx2-cd34.jpg","look":"dark","sky":"blue","rights_confirmed":false},
     {"id":"old","path":"home-mx0-ef56.jpg","look":"light","sky":"#ffffff","rights_confirmed":true},
     {"id":"dusk","path":"home-mx3-gh78.jpg","look":"dusk","rights_confirmed":true},
     {"id":"bad","path":"../list.json","look":"dark","rights_confirmed":true}]
    """

    func testOnePhotoPerLookTheNewest() {
        let list = WaqarRemoteHomePhotos.decode(Data(sample.utf8))
        XCTAssertEqual(list.map(\.id), ["a", "b"], "unknown looks and paths that leave the folder are dropped")
        XCTAssertEqual(list[0].skyHex, 0xA0B0C0)
        XCTAssertNil(list[1].skyHex, "a sky that is not a colour is ignored")
    }

    func testBadReplyGivesNothing() {
        XCTAssertTrue(WaqarRemoteHomePhotos.decode(Data("{\"message\":\"nope\"}".utf8)).isEmpty)
    }

    func testPhotoStaysInsideItsFolder() {
        let list = WaqarRemoteHomePhotos.decode(Data(sample.utf8))
        XCTAssertEqual(WaqarRemoteHomePhotos.file(for: list[0]).deletingLastPathComponent().lastPathComponent, "HomePhotos")
        XCTAssertEqual(WaqarRemoteHomePhotos.photoURL(list[0].path)?.absoluteString,
                       "https://oirphxkoynjmqwaloexa.supabase.co/storage/v1/object/public/home-backgrounds/home-mx1-ab12.jpg")
    }
}
