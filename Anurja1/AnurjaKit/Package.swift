// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "AnurjaKit",
    platforms: [.iOS(.v17), .watchOS(.v10), .macOS(.v14)],
    products: [
        .library(name: "AnurjaKit", targets: ["AnurjaKit"])
    ],
    targets: [
        .target(name: "AnurjaKit"),
        .testTarget(name: "AnurjaKitTests", dependencies: ["AnurjaKit"], resources: [.copy("Fixtures")])
    ]
)
