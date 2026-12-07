// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "HuggingNewsKit",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "HuggingNewsKit", targets: ["HuggingNewsKit"])],
    targets: [
        .target(
            name: "HuggingNewsKit",
            swiftSettings: [.enableUpcomingFeature("NonisolatedNonsendingByDefault")]
        ),
        .testTarget(
            name: "HuggingNewsKitTests",
            dependencies: ["HuggingNewsKit"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
