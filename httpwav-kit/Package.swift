// swift-tools-version: 6.2
import PackageDescription

let appLayer: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
]

let package = Package(
    name: "httpwav-kit",
    defaultLocalization: "en",
    platforms: [.macOS("27.0"), .iOS("27.0"), .watchOS("27.0")],
    products: [
        .library(name: "Tokens", targets: ["Tokens"]),
        .library(name: "DesignSystem", targets: ["DesignSystem"]),
        .library(name: "NavidromeKit", targets: ["NavidromeKit"]),
        .library(name: "LibraryStore", targets: ["LibraryStore"]),
        .library(name: "AudioEngine", targets: ["AudioEngine"]),
        .library(name: "httpwavCore", targets: ["httpwavCore"]),
        .library(name: "MacFeature", targets: ["MacFeature"]),
        .library(name: "MobileFeature", targets: ["MobileFeature"]),
        .library(name: "WidgetFeature", targets: ["WidgetFeature"]),
        .library(name: "WatchFeature", targets: ["WatchFeature"]),
    ],
    dependencies: [
        .package(url: "https://github.com/cbpowell/MarqueeLabel", from: "4.5.3"),
        .package(url: "https://github.com/LeoNatan/LNPopupUI", from: "4.0.6"),
        .package(url: "https://github.com/TelemetryDeck/SwiftSDK", from: "3.0.2"),
    ],
    targets: [
        // MARK: - Foundation

        .target(name: "Tokens"),

        .target(name: "NavidromeKit", resources: [.process("Resources")]),

        .target(name: "LibraryStore", dependencies: ["NavidromeKit"]),

        .target(name: "AudioEngine", resources: [.process("Resources")]),

        .target(
            name: "DesignSystem",
            dependencies: ["Tokens", "LibraryStore"],
            resources: [.process("Resources"), .process("CoverGrain.metal")]
        ),

        .target(name: "NowPlayingShare"),

        .target(name: "Onboarding", dependencies: ["Tokens"], resources: [.process("Resources")]),

        .target(name: "WatchLink", dependencies: ["NowPlayingShare"]),

        .target(name: "WatchServer", dependencies: ["NavidromeKit", "NowPlayingShare", "WatchLink"]),

        .target(name: "RemoteLink"),

        .target(name: "Telemetry", dependencies: [.product(name: "TelemetryDeck", package: "SwiftSDK")]),

        // MARK: - App layers

        .target(
            name: "httpwavCore",
            dependencies: ["Tokens", "NavidromeKit", "LibraryStore", "AudioEngine", "NowPlayingShare"],
            swiftSettings: appLayer
        ),

        .target(
            name: "MacFeature",
            dependencies: [
                "httpwavCore", "DesignSystem", "Tokens", "LibraryStore", "NavidromeKit", "AudioEngine", "RemoteLink",
                "Telemetry", "Onboarding",
            ],
            swiftSettings: appLayer
        ),

        .target(
            name: "MobileFeature",
            dependencies: [
                "httpwavCore", "DesignSystem", "Tokens", "LibraryStore", "NavidromeKit", "AudioEngine", "NowPlayingShare",
                "WatchLink", "RemoteLink", "Telemetry", "Onboarding",
                .product(name: "MarqueeLabel", package: "MarqueeLabel", condition: .when(platforms: [.iOS])),
                .product(name: "LNPopupUI-Static", package: "LNPopupUI", condition: .when(platforms: [.iOS])),
            ],
            swiftSettings: appLayer
        ),

        .target(
            name: "WidgetFeature",
            dependencies: ["Tokens", "NowPlayingShare"],
            resources: [.process("Resources")]
        ),

        .target(
            name: "WatchFeature",
            dependencies: ["Tokens", "NavidromeKit", "NowPlayingShare", "WatchLink", "WatchServer", "Telemetry", "Onboarding"],
            resources: [.process("Resources")],
            swiftSettings: appLayer
        ),

        // MARK: - Tests

        .testTarget(
            name: "NavidromeKitTests",
            dependencies: ["NavidromeKit"],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(name: "LibraryStoreTests", dependencies: ["LibraryStore", "NavidromeKit"]),
        .testTarget(
            name: "AudioEngineTests",
            dependencies: ["AudioEngine"],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(name: "DesignSystemTests", dependencies: ["DesignSystem", "LibraryStore"]),
        .testTarget(name: "MacFeatureTests", dependencies: ["MacFeature", "RemoteLink"]),
        .testTarget(name: "httpwavCoreTests", dependencies: ["httpwavCore"]),
        .testTarget(name: "NowPlayingShareTests", dependencies: ["NowPlayingShare"]),
        .testTarget(name: "WatchLinkTests", dependencies: ["WatchLink", "NowPlayingShare"]),
        .testTarget(name: "WatchServerTests", dependencies: ["WatchServer", "NavidromeKit", "WatchLink"]),
        .testTarget(name: "OnboardingTests", dependencies: ["Onboarding"]),
        .testTarget(name: "RemoteLinkTests", dependencies: ["RemoteLink"]),
        .testTarget(
            name: "TelemetryTests",
            dependencies: ["Telemetry", .product(name: "TelemetryDeck", package: "SwiftSDK")]
        ),
    ],
    swiftLanguageModes: [.v6]
)

