// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "WaqarWords", platforms: [.iOS(.v16), .macOS(.v13)], products: [.library(name: "WaqarWords", targets: ["WaqarWords"])], targets: [.target(name: "WaqarWords"), .testTarget(name: "WaqarWordsTests", dependencies: ["WaqarWords"])])
