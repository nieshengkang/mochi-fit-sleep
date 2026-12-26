// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "IOSHeartRateReplay",
    products: [
        .executable(name: "ios-hrs-replay", targets: ["ReplayCLI"])
    ],
    targets: [
        .target(name: "HRSProbe"),
        .executableTarget(name: "ReplayCLI", dependencies: ["HRSProbe"]),
        .testTarget(name: "HRSProbeTests", dependencies: ["HRSProbe"])
    ]
)
