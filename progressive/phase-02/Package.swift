// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WaqarLocalState",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [.library(name: "WaqarLocalStateCore", targets: ["WaqarLocalStateCore"])],
    targets: [
        .target(name: "WaqarLocalStateCore"),
        .testTarget(name: "WaqarLocalStateCoreTests", dependencies: ["WaqarLocalStateCore"])
    ]
)
