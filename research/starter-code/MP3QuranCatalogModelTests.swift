import Foundation

// Minimal Swift/Foundation-only tests that run without an Xcode project.
// Run: swiftc MP3QuranCatalogModels.swift MP3QuranCatalogModelTests.swift -o /tmp/waqar_catalog_tests
//      /tmp/waqar_catalog_tests catalog_fixture.json
@main struct MP3QuranCatalogModelTests {
    static func main() throws {
        guard CommandLine.arguments.count > 1 else {
            fatalError("Pass the path to catalog_fixture.json")
        }
        let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
        let catalog = try JSONDecoder().decode(MP3QuranCatalog.self, from: data)
        precondition(catalog.reciters.count == 2)
        let hafs = catalog.reciters[0].moshaf[0]
        precondition(hafs.isHafs)
        precondition(hafs.availableSurahNumbers == Set([1, 18, 114]))
        precondition(hafs.offersSurah(18))
        precondition(!hafs.offersSurah(2)) // No fake playback for missing chapters
        precondition(hafs.validatedServerBaseURL != nil)
        let other = catalog.reciters[1].moshaf[0]
        precondition(!other.isHafs)
        precondition(other.availableSurahNumbers == Set([1]))
        precondition(other.validatedServerBaseURL == nil) // Block insecure HTTP
        precondition(ApprovedReciters.namesArabic.count == 5)
        print("PASS: catalog decoding, Hafs filtering, 1...114 range, missing surah, secure URL checks")
    }
}
