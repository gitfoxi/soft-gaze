// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SoftGaze",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "SoftGazeCore"),
        .executableTarget(name: "SoftGaze", dependencies: ["SoftGazeCore"]),
        .testTarget(name: "SoftGazeCoreTests", dependencies: ["SoftGazeCore"]),
    ]
)
