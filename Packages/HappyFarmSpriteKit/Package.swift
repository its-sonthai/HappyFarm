// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HappyFarmSpriteKit",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "HappyFarmSpriteKit",
            targets: ["HappyFarmSpriteKit"]
        )
    ],
    dependencies: [
        .package(path: "../HappyFarmCore")
    ],
    targets: [
        .target(
            name: "HappyFarmSpriteKit",
            dependencies: [
                .product(name: "HappyFarmCore", package: "HappyFarmCore")
            ],
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "HappyFarmSpriteKitTests",
            dependencies: ["HappyFarmSpriteKit", "HappyFarmCore"]
        )
    ]
)
