// swift-tools-version: 6.2
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "MaturantiAPI",
    platforms: [
        .iOS(.v26),
        .macOS(.v26),
        .watchOS(.v26),
    ],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "MaturantiAPI",
            targets: ["MaturantiAPI"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/marksands/BetterCodable", branch: "master"),
        .package(url: "https://github.com/kishikawakatsumi/KeychainAccess", branch: "master"),
    ],
    targets: [
        .target(
            name: "MaturantiAPI",
            dependencies: [
                "BetterCodable",
                "KeychainAccess",
            ]
        ),
    ]
)
