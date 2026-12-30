// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OpenDevTools",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "OpenDevTools", targets: ["OpenDevTools"])
    ],
    targets: [
        .systemLibrary(
            name: "COdtCore",
            path: "Sources/COdtCore"
        ),
        .executableTarget(
            name: "OpenDevTools",
            dependencies: ["COdtCore"],
            path: "Sources/OpenDevTools",
            linkerSettings: [
                .unsafeFlags(["-L../build", "-lodtcore"])
            ]
        )
    ]
)
