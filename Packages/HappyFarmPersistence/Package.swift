// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HappyFarmPersistence",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "HappyFarmPersistence",
            targets: ["HappyFarmPersistence"]
        )
    ],
    dependencies: [
        .package(path: "../HappyFarmCore")
    ],
    targets: [
        .target(
            name: "HappyFarmPersistence",
            dependencies: [
                .product(name: "HappyFarmCore", package: "HappyFarmCore")
            ]
        ),
        .testTarget(
            name: "HappyFarmPersistenceTests",
            dependencies: ["HappyFarmPersistence", "HappyFarmCore"]
        )
    ]
)
