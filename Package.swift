// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "MenubarTodo",
    platforms: [.macOS(.v15)],
    targets: [
        // Model + persistence, kept separate so it can be unit tested.
        .target(name: "TodoCore"),
        // The headless menu-bar app (status item + black SwiftUI panel).
        .executableTarget(name: "MenubarTodo", dependencies: ["TodoCore"]),
        .testTarget(name: "TodoCoreTests", dependencies: ["TodoCore"]),
    ],
    swiftLanguageModes: [.v5]
)
