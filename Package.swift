// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "VoltGuard",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v11)
    ],
    products: [
        .executable(
            name: "VoltGuard",
            targets: ["VoltGuard"]
        ),
        .executable(
            name: "VoltGuardHelper",
            targets: ["VoltGuardHelper"]
        ),
        .library(
            name: "VoltGuardCore",
            targets: ["VoltGuardCore"]
        )
    ],
    dependencies: [],
    targets: [
        .target(
            name: "VoltGuardCore",
            dependencies: [],
            path: "VoltGuardCore",
            sources: [
                "HelperProtocol.swift",
                "BatteryModels.swift",
                "UserDefaults+Keys.swift"
            ]
        ),
        .executableTarget(
            name: "VoltGuard",
            dependencies: ["VoltGuardCore"],
            path: "VoltGuard",
            exclude: [
                "Info.plist",
                "VoltGuard.entitlements"
            ],
            resources: [
                .copy("Resources")
            ]
        ),
        .executableTarget(
            name: "VoltGuardHelper",
            dependencies: ["VoltGuardCore"],
            path: "VoltGuardHelper",
            exclude: ["Info.plist", "VoltGuardHelper.entitlements"]
        ),
        .testTarget(
            name: "VoltGuardTests",
            dependencies: ["VoltGuard"],
            path: "VoltGuardTests"
        )
    ]
)
