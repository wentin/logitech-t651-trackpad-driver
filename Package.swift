// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "T651Driver",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "t651-driver", targets: ["T651Driver"])
    ],
    targets: [
        .executableTarget(name: "T651Driver"),
        .testTarget(name: "T651DriverTests", dependencies: ["T651Driver"])
    ]
)
