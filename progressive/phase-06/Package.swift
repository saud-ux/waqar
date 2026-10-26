// swift-tools-version: 5.9
import PackageDescription
let package = Package(
  name: "WaqarAudioPlaybackCore",
  platforms: [.iOS(.v16), .macOS(.v13)],
  products: [.library(name:"WaqarAudioPlaybackCore",targets:["WaqarAudioPlaybackCore"])],
  targets: [
    .target(name:"WaqarAudioPlaybackCore"),
    .testTarget(name:"WaqarAudioPlaybackCoreTests",dependencies:["WaqarAudioPlaybackCore"])
  ]
)
