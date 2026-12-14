// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "CullerCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "CullerCore", targets: ["CullerCore"]),
    ],
    targets: [
        .target(name: "CullerCore"),
        .testTarget(
            name: "CullerCoreTests",
            dependencies: ["CullerCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
