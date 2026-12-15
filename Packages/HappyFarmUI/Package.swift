// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HappyFarmUI",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "HappyFarmUI",
            targets: ["HappyFarmUI"]
        )
    ],
    dependencies: [
        .package(path: "../HappyFarmCore"),
        .package(path: "../HappyFarmSpriteKit"),
        .package(path: "../HappyFarmMonetization")
    ],
    targets: [
        .target(
            name: "HappyFarmUI",
            dependencies: [
                .product(name: "HappyFarmCore", package: "HappyFarmCore"),
                .product(name: "HappyFarmSpriteKit", package: "HappyFarmSpriteKit"),
                .product(name: "HappyFarmMonetization", package: "HappyFarmMonetization")
            ]
        )
    ]
)
