// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BeatMotion",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "BeatCore"),
        .target(name: "MotionKit", dependencies: ["BeatCore"]),
        .target(name: "BubbleCore", dependencies: ["BeatCore"]),
        .target(name: "BubbleDiver", dependencies: ["BeatCore", "BubbleCore", "MotionKit"]),
        .executableTarget(name: "BeatMotion", dependencies: ["BeatCore", "MotionKit", "BubbleDiver"]),
        .testTarget(name: "BeatCoreTests", dependencies: ["BeatCore"]),
        .testTarget(name: "BubbleCoreTests", dependencies: ["BubbleCore", "BeatCore"]),
        .testTarget(name: "BeatMotionTests", dependencies: ["BeatMotion", "BeatCore", "BubbleCore", "MotionKit", "BubbleDiver"]),
    ]
)
