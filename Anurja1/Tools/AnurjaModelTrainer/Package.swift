// swift-tools-version: 5.10
import PackageDescription

// Trains Anurja's exercise classifier with Create ML on a Mac. Not part of
// any app target.
let package = Package(
    name: "AnurjaModelTrainer",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "../../AnurjaKit")],
    targets: [
        .target(name: "TrainerCore", dependencies: ["AnurjaKit"]),
        .executableTarget(name: "AnurjaModelTrainer", dependencies: ["TrainerCore"]),
        .testTarget(name: "TrainerCoreTests", dependencies: ["TrainerCore"]),
    ]
)
