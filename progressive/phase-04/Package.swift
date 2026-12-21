// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "WaqarAdhkar", platforms: [.iOS(.v16), .macOS(.v13)], products: [.library(name: "WaqarAdhkarCore", targets: ["WaqarAdhkarCore"])], dependencies: [.package(path: "../phase-08/WaqarWords")], targets: [.target(name: "WaqarAdhkarCore", dependencies: [.product(name: "WaqarWords", package: "WaqarWords")], resources: [.process("Resources/waqar_adhkar_candidates_ar.json")]),.testTarget(name: "WaqarAdhkarCoreTests", dependencies: ["WaqarAdhkarCore"])])
