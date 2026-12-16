// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "SoundBoost",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "SoundBoostCore"),
        .executableTarget(name: "SoundBoostApp", dependencies: ["SoundBoostCore"]),
        .testTarget(name: "SoundBoostCoreTests", dependencies: ["SoundBoostCore"]),
    ]
)
