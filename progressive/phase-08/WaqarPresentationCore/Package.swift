// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "WaqarPresentationCore", platforms: [.iOS(.v17), .macOS(.v13)], products: [.library(name: "WaqarPresentationCore", targets: ["WaqarPresentationCore"])], targets: [.target(name: "WaqarPresentationCore"), .testTarget(name: "WaqarPresentationCoreTests", dependencies: ["WaqarPresentationCore"])])
