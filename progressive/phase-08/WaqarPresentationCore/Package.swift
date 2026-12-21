// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "WaqarPresentationCore", platforms: [.iOS(.v17), .macOS(.v13)], products: [.library(name: "WaqarPresentationCore", targets: ["WaqarPresentationCore"])], dependencies: [.package(path: "../WaqarWords")], targets: [.target(name: "WaqarPresentationCore", dependencies: [.product(name: "WaqarWords", package: "WaqarWords")]), .testTarget(name: "WaqarPresentationCoreTests", dependencies: ["WaqarPresentationCore"])])
