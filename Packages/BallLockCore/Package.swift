// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BallLockCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "BallLockCore", targets: ["BallLockCore"]),
    ],
    targets: [
        .target(name: "BallLockCore"),
        .testTarget(name: "BallLockCoreTests", dependencies: ["BallLockCore"]),
    ]
)
