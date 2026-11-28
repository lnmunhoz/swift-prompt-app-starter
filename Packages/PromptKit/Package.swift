// swift-tools-version: 6.2
// Everything an app built from this template shares. The app target keeps only what makes it
// that app: AppConfig, its Card and CardView, the icon. A target may only import the targets it
// lists, so the compiler keeps these boundaries:
//
//   ChatFeature   the chat screen, message rows, conversation list
//     ├─ DesignSystem  the composer and other shared views
//     ├─ Mic           the mic
//     ├─ Persistence   Conversation and Message (SwiftData)
//     └─ Generation    Generator, the models behind it, the card protocol
import PackageDescription

/// View and SwiftData code runs on the main actor unless it says otherwise, like the app target.
let mainActor: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
]

/// Model calls run off the main actor.
let offMain: [SwiftSetting] = [
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
]

let package = Package(
    name: "PromptKit",
    platforms: [.iOS(.v26)],
    products: [
        .library(name: "PromptKit", targets: ["ChatFeature", "DesignSystem", "Generation", "Mic", "Persistence"])
    ],
    dependencies: [
        // One API for Apple's on-device model, Claude, OpenAI-compatible servers (OpenRouter) and more.
        .package(url: "https://github.com/huggingface/AnyLanguageModel", from: "1.4.1"),
        // Already one of AnyLanguageModel's; named here so Generation can wrap its HTTP transport.
        .package(url: "https://github.com/apple/swift-http-types", from: "1.0.0"),
    ],
    targets: [
        .target(
            name: "Generation",
            dependencies: [
                .product(name: "AnyLanguageModel", package: "AnyLanguageModel"),
                .product(name: "HTTPTypes", package: "swift-http-types"),
            ],
            swiftSettings: offMain
        ),
        .target(name: "Persistence", dependencies: ["Generation"], swiftSettings: mainActor),
        .target(name: "Mic", swiftSettings: mainActor),
        .target(name: "DesignSystem", swiftSettings: mainActor),
        .target(
            name: "ChatFeature",
            dependencies: ["DesignSystem", "Generation", "Mic", "Persistence"],
            swiftSettings: mainActor
        ),
        .testTarget(name: "GenerationTests", dependencies: ["Generation"], swiftSettings: offMain),
        .testTarget(name: "PersistenceTests", dependencies: ["Persistence"], swiftSettings: mainActor),
        .testTarget(name: "MicTests", dependencies: ["Mic"], swiftSettings: mainActor),
    ]
)
