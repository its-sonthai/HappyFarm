// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HappyFarmMonetization",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "HappyFarmMonetization",
            targets: ["HappyFarmMonetization"]
        )
    ],
    dependencies: [
        .package(path: "../HappyFarmCore")
    ],
    targets: [
        .target(
            name: "HappyFarmMonetization",
            dependencies: [
                .product(name: "HappyFarmCore", package: "HappyFarmCore")
            ]
        ),
        .testTarget(
            name: "HappyFarmMonetizationTests",
            dependencies: ["HappyFarmMonetization", "HappyFarmCore"]
        )
    ]
)
