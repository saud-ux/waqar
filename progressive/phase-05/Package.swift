// swift-tools-version: 5.9
import PackageDescription
let package = Package(
  name: "WaqarQuranCore",
  platforms: [.iOS(.v16),.macOS(.v13)],
  products: [.library(name:"WaqarQuranCore",targets:["WaqarQuranCore"])],
  targets: [
    // Linux only: Apple SDKs ship their own SQLite3 module. Linking Homebrew's macOS dylib breaks iOS builds.
    .systemLibrary(name:"CSQLite",pkgConfig:"sqlite3",providers:[.apt(["libsqlite3-dev"])]),
    .target(name:"WaqarQuranCore",dependencies:[.target(name:"CSQLite",condition:.when(platforms:[.linux]))]),
    .testTarget(name:"WaqarQuranCoreTests",dependencies:["WaqarQuranCore",.target(name:"CSQLite",condition:.when(platforms:[.linux]))])
  ]
)
