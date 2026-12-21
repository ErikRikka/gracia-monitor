// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "GraciaMonitor",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "GraciaMonitorCore",
            targets: ["GraciaMonitorCore"]
        ),
        .executable(
            name: "GraciaMonitor",
            targets: ["GraciaMonitor"]
        )
    ],
    targets: [
        .target(
            name: "GraciaMonitorCore",
            path: "Sources/GraciaMonitorCore"
        ),
        .executableTarget(
            name: "GraciaMonitor",
            dependencies: ["GraciaMonitorCore"],
            path: "Sources/GraciaMonitor"
        ),
        .testTarget(
            name: "GraciaMonitorCoreTests",
            dependencies: ["GraciaMonitorCore"],
            path: "Tests/GraciaMonitorCoreTests"
        )
    ]
)
