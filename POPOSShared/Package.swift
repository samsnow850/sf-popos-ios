// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "POPOSShared",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
        .watchOS(.v10)
    ],
    products: [
        .library(name: "POPOSShared", targets: ["POPOSShared"])
    ],
    targets: [
        .target(
            name: "POPOSShared",
            dependencies: [],
            path: "Sources/POPOSShared"
        ),
        .testTarget(
            name: "POPOSSharedTests",
            dependencies: ["POPOSShared"],
            path: "Tests/POPOSSharedTests",
            resources: [.copy("Fixtures")]
        )
    ]
)
