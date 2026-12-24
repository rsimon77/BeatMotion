// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BeatMotion",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "BeatCore"),
        .executableTarget(name: "BeatMotion", dependencies: ["BeatCore"]),
        .testTarget(name: "BeatCoreTests", dependencies: ["BeatCore"]),
        .testTarget(name: "BeatMotionTests", dependencies: ["BeatMotion", "BeatCore"]),
    ]
)
