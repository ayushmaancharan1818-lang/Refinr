// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Refinr",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "Refinr"),
        .testTarget(name: "RefinrTests", dependencies: ["Refinr"]),
    ]
)
