// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SkeletonKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v13)],
    products: [
        .library(name: "SkeletonKit", targets: ["SkeletonKit"])
    ],
    targets: [
        .target(name: "SkeletonKit", resources: [.process("Resources")]),
        .testTarget(name: "SkeletonKitTests", dependencies: ["SkeletonKit"])
    ]
)
