// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ThingsAlike",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "ThingsCore",
            targets: ["ThingsCore"]
        ),
        .executable(
            name: "ThingsAlike",
            targets: ["ThingsAlike"]
        )
    ],
    targets: [
        .target(
            name: "ThingsCore",
            path: "Sources/ThingsCore",
            linkerSettings: [
                .linkedFramework("EventKit"),
                .linkedFramework("UserNotifications")
            ]
        ),
        .executableTarget(
            name: "ThingsAlike",
            dependencies: ["ThingsCore"],
            path: "Sources/ThingsAlike",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("EventKit"),
                .linkedFramework("UserNotifications")
            ]
        ),
        .testTarget(
            name: "ThingsCoreTests",
            dependencies: ["ThingsCore"],
            path: "Tests/ThingsCoreTests"
        )
    ]
)
