// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "patatata-browser",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "PatatataBrowser", targets: ["PatatataBrowser"])],
    targets: [
        .executableTarget(
            name: "PatatataBrowser",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("IOKit"),
                .linkedFramework("WebKit"),
            ]
        ),
        .testTarget(name: "PatatataBrowserTests", dependencies: ["PatatataBrowser"]),
    ]
)
