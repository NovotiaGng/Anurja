// swift-tools-version: 5.10
import PackageDescription

let swiftLint: Target.PluginUsage = .plugin(name: "SwiftLintBuildToolPlugin", package: "SwiftLintPlugins")

let package = Package(
    name: "AnurjaKit",
    platforms: [.iOS(.v17), .watchOS(.v10), .macOS(.v14)],
    products: [
        .library(name: "AnurjaKit", targets: ["AnurjaKit"])
    ],
    dependencies: [
        .package(url: "https://github.com/SimplyDanny/SwiftLintPlugins", exact: "0.65.1")
    ],
    targets: [
        .target(name: "AnurjaKit", plugins: [swiftLint]),
        .testTarget(
            name: "AnurjaKitTests", dependencies: ["AnurjaKit"], resources: [.copy("Fixtures")], plugins: [swiftLint])
    ]
)
