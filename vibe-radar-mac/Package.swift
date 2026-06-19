// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "VibeRadarMac",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(name: "VibeRadarCore", targets: ["VibeRadarCore"]),
        .executable(name: "VibeRadar", targets: ["VibeRadarApp"]),
        .executable(name: "VibeRadarCoreChecks", targets: ["VibeRadarCoreChecks"])
    ],
    targets: [
        .target(name: "VibeRadarCore"),
        .executableTarget(
            name: "VibeRadarApp",
            dependencies: ["VibeRadarCore"],
            resources: [
                .process("Resources")
            ]
        ),
        .executableTarget(
            name: "VibeRadarCoreChecks",
            dependencies: ["VibeRadarCore"]
        )
    ]
)
