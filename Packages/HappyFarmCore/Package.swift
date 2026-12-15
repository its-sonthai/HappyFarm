// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HappyFarmCore",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "HappyFarmCore",
            targets: ["HappyFarmCore"]
        )
    ],
    targets: [
        .target(
            name: "HappyFarmCore",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "HappyFarmCoreTests",
            dependencies: ["HappyFarmCore"]
        )
    ]
)
