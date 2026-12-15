// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "ZeroNit",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "ZeroNit", targets: ["ZeroNit"])
    ],
    targets: [
        .executableTarget(
            name: "ZeroNit",
            path: "Sources/ZeroNit",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ApplicationServices")
            ]
        )
    ]
)
