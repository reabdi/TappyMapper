// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "TappyMapper",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "TappyCore"),
        .executableTarget(name: "TappyMapper", dependencies: ["TappyCore"]),
        .testTarget(name: "TappyCoreTests", dependencies: ["TappyCore"]),
    ]
)
