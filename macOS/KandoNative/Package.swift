// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "KandoNative",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "KandoNative", targets: ["KandoNative"])
    ],
    targets: [
        .executableTarget(
            name: "KandoNative",
            path: "Sources/KandoNative"
        ),
        .testTarget(
            name: "KandoNativeTests",
            dependencies: ["KandoNative"],
            path: "Tests/KandoNativeTests"
        )
    ]
)
