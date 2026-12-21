// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "WaqarPrayerCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [.library(name: "WaqarPrayerCore", targets: ["WaqarPrayerCore"])],
    dependencies: [.package(path: "../phase-08/WaqarWords")],
    targets: [
        .target(name: "WaqarPrayerCore", dependencies: [.product(name: "WaqarWords", package: "WaqarWords")]),
        .testTarget(name: "WaqarPrayerCoreTests", dependencies: ["WaqarPrayerCore"])
    ]
)
