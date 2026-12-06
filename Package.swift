// swift-tools-version: 6.0
import PackageDescription

let strictSwift: [SwiftSetting] = [.unsafeFlags(["-warnings-as-errors"])]

let package = Package(
    name: "WindowTiling",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "WindowTilingCore", swiftSettings: strictSwift),
        .executableTarget(name: "WindowTiling", dependencies: ["WindowTilingCore"], swiftSettings: strictSwift),
        .executableTarget(
            name: "WindowTilingTests", dependencies: ["WindowTilingCore"], path: "Tests", swiftSettings: strictSwift),
    ],
    swiftLanguageModes: [.v6]
)
