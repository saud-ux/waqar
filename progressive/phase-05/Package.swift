// swift-tools-version: 5.9
import PackageDescription
let package = Package(
  name: "WaqarQuranCore",
  platforms: [.iOS(.v16),.macOS(.v13)],
  products: [.library(name:"WaqarQuranCore",targets:["WaqarQuranCore"])],
  targets: [
    .systemLibrary(name:"CSQLite",pkgConfig:"sqlite3",providers:[.apt(["libsqlite3-dev"]),.brew(["sqlite3"])]),
    .target(name:"WaqarQuranCore",dependencies:["CSQLite"]),
    .testTarget(name:"WaqarQuranCoreTests",dependencies:["WaqarQuranCore","CSQLite"])
  ]
)
