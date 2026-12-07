// swift-tools-version: 5.9

import PackageDescription

/// TrainCore: the app's pure logic and data model, testable with `swift test`
/// on the Mac — no simulator, no app host. See docs/CORE_GUIDE.md.
let package = Package(
    name: "TrainCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "TrainCore", targets: ["TrainCore"]),
        .executable(name: "plan-lint", targets: ["plan-lint"]),
    ],
    targets: [
        .target(
            name: "TrainCore",
            resources: [.process("Resources")]
        ),
        // `swift run plan-lint <file>`: validate a plan outside the app.
        .executableTarget(
            name: "plan-lint",
            dependencies: ["TrainCore"]
        ),
        .testTarget(
            name: "TrainCoreTests",
            dependencies: ["TrainCore"]
        ),
    ]
)
