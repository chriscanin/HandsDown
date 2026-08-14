// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "HandsDown",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "HandsDownCore", path: "Sources/HandsDownCore"),
        .executableTarget(
            name: "HandsDown",
            dependencies: ["HandsDownCore"],
            path: "Sources/HandsDownApp"
        ),
        .testTarget(
            name: "HandsDownCoreTests",
            dependencies: ["HandsDownCore"],
            path: "Tests/HandsDownCoreTests"
        ),
    ]
)
