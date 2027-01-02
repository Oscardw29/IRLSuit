// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "IRLSuitCore",
    platforms: [.iOS("26.0"), .macOS("15.0")],
    products: [.library(name: "IRLSuitCore", targets: ["IRLSuitCore"])],
    targets: [
        .target(name: "IRLSuitCore"),
        .testTarget(name: "IRLSuitCoreTests", dependencies: ["IRLSuitCore"]),
    ]
)
