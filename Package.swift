// swift-tools-version: 6.0
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "ChidoriMenu",
    platforms: [.iOS(.v18), .macCatalyst(.v18)],
    products: [
        .library(
            name: "ChidoriMenu",
            targets: ["ChidoriMenu"]
        ),
    ],
    targets: [
        .target(name: "ChidoriMenu"),
        .testTarget(name: "ChidoriMenuTests", dependencies: ["ChidoriMenu"]),
    ]
)
