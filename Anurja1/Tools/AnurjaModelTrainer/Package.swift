// swift-tools-version: 5.10
import PackageDescription

let swiftLint: Target.PluginUsage = .plugin(name: "SwiftLintBuildToolPlugin", package: "SwiftLintPlugins")

// Trains Anurja's exercise classifier with Create ML on a Mac. Not part of
// any app target.
let package = Package(
    name: "AnurjaModelTrainer",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(path: "../../AnurjaKit"),
        .package(url: "https://github.com/SimplyDanny/SwiftLintPlugins", exact: "0.65.1")
    ],
    targets: [
        .target(name: "TrainerCore", dependencies: ["AnurjaKit"], plugins: [swiftLint]),
        .executableTarget(name: "AnurjaModelTrainer", dependencies: ["TrainerCore"], plugins: [swiftLint]),
        .testTarget(name: "TrainerCoreTests", dependencies: ["TrainerCore"], plugins: [swiftLint])
    ]
)
