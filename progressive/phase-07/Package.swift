// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "WaqarPrayerCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [.library(name: "WaqarPrayerCore", targets: ["WaqarPrayerCore"])],
    targets: [
        .target(name: "WaqarPrayerCore"),
        .testTarget(name: "WaqarPrayerCoreTests", dependencies: ["WaqarPrayerCore"])
    ]
)
