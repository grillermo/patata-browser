// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "LockedIn",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "LockedIn", targets: ["LockedIn"])],
    targets: [
        .executableTarget(
            name: "LockedIn",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("IOKit"),
                .linkedFramework("WebKit"),
            ]
        ),
        .testTarget(name: "LockedInTests", dependencies: ["LockedIn"]),
    ]
)
