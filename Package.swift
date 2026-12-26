// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BeatMotion",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "BeatCore"),
        .target(name: "SolidKit"),
        .target(name: "MotionKit", dependencies: ["BeatCore"]),
        .target(name: "BubbleCore", dependencies: ["BeatCore"]),
        .target(name: "BubbleDiver", dependencies: ["BeatCore", "BubbleCore", "MotionKit"]),
        .target(name: "FruitCore", dependencies: ["BeatCore"]),
        .target(name: "FruitStorm", dependencies: ["BeatCore", "FruitCore", "MotionKit", "SolidKit"]),
        .target(name: "FoamCore", dependencies: ["BeatCore"]),
        .target(name: "FoamParade", dependencies: ["BeatCore", "FoamCore", "MotionKit", "SolidKit"]),
        .executableTarget(name: "BeatMotion", dependencies: ["BeatCore", "MotionKit", "BubbleDiver", "FruitCore", "FruitStorm", "FoamCore", "FoamParade"]),
        .testTarget(name: "BeatCoreTests", dependencies: ["BeatCore"]),
        .testTarget(name: "BubbleCoreTests", dependencies: ["BubbleCore", "BeatCore"]),
        .testTarget(name: "FruitCoreTests", dependencies: ["FruitCore", "BeatCore"]),
        .testTarget(name: "FoamCoreTests", dependencies: ["FoamCore", "BeatCore"]),
        .testTarget(name: "BeatMotionTests", dependencies: ["BeatMotion", "BeatCore", "BubbleCore", "MotionKit", "BubbleDiver", "FruitCore", "FruitStorm", "FoamCore", "FoamParade", "SolidKit"]),
    ]
)
