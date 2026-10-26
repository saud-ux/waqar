// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "WaqarAudioCatalog",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [.library(name: "WaqarAudioCatalogCore", targets: ["WaqarAudioCatalogCore"])],
    targets: [
        .target(name: "WaqarAudioCatalogCore"),
        .testTarget(name: "WaqarAudioCatalogCoreTests", dependencies: ["WaqarAudioCatalogCore"])
    ]
)
