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
        .target(
            name: "ZeroNitCore",
            path: "Sources/ZeroNitCore",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .executableTarget(
            name: "ZeroNit",
            dependencies: ["ZeroNitCore"],
            path: "Sources/ZeroNit"
        ),
        .testTarget(
            name: "ZeroNitTests",
            dependencies: ["ZeroNitCore"],
            path: "Tests/ZeroNitTests"
        )
    ]
)
