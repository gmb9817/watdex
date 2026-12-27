// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Watdex",
    platforms: [.macOS(.v14), .watchOS(.v10)],
    targets: [
        .target(name: "WatdexCore", path: "Core"),
        .testTarget(name: "WatdexTests", dependencies: ["WatdexCore"], path: "Tests")
    ]
)
