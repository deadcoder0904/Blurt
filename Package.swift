// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Blurt",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "Blurt", targets: ["Blurt"])
    ],
    dependencies: [
        .package(url: "https://github.com/sindresorhus/Defaults", from: "9.0.0"),
        .package(url: "https://github.com/sindresorhus/LaunchAtLogin-Modern", from: "1.1.0"),
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", from: "2.0.0"),
        .package(url: "https://github.com/sindresorhus/Settings", from: "3.1.0"),
        .package(url: "https://github.com/krisk/fuse-swift", exact: "2.0.0-rc.1")
    ],
    targets: [
        .executableTarget(
            name: "Blurt",
            dependencies: [
                "Defaults",
                .product(name: "LaunchAtLogin", package: "LaunchAtLogin-Modern"),
                "KeyboardShortcuts",
                "Settings",
                .product(name: "Fuse", package: "fuse-swift")
            ],
            path: "Sources",
            resources: [
                .copy("Resources/AppIcon.svg"),
                .copy("Resources/default-snippets.json")
            ]
        ),
        .testTarget(
            name: "BlurtTests",
            dependencies: [
                "Blurt",
                .product(name: "Fuse", package: "fuse-swift")
            ],
            path: "Tests"
        )
    ]
)
