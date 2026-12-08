// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "LockInCore",
    platforms: [.iOS(.v16), .macOS(.v12)],
    products: [.library(name: "LockInCore", targets: ["LockInCore"])],
    targets: [
        .target(name: "LockInCore"),
        .testTarget(name: "LockInCoreTests", dependencies: ["LockInCore"]),
    ]
)
