// swift-tools-version: 6.4

import PackageDescription

/// The settings every target is built with, matching The Ballad of Connaught Square: nonisolated
/// by default, with approachable concurrency.
let swiftSettings: [SwiftSetting] = [
    .defaultIsolation(nil),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("MemberImportVisibility"),
]

let package = Package(
    name: "PerformanceKit",
    platforms: [
        .iOS(.v27),
        .macOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "PerformanceUtilities", targets: ["PerformanceUtilities"]),
        .library(name: "PerformanceMusic", targets: ["PerformanceMusic"]),
        .library(name: "PerformanceSpeech", targets: ["PerformanceSpeech"]),
        .library(name: "PerformanceTestSupport", targets: ["PerformanceTestSupport"]),
    ],
    targets: [
        .target(
            name: "PerformanceUtilities",
            swiftSettings: swiftSettings
        ),
        .target(
            name: "PerformanceMusic",
            dependencies: ["PerformanceUtilities"],
            resources: [
                .copy("Resources/GeneralUser GS MuseScore v1.442.sf2"),
                .copy("Resources/GeneralUser GS LICENSE.txt"),
            ],
            swiftSettings: swiftSettings
        ),
        .target(
            name: "PerformanceSpeech",
            dependencies: ["PerformanceUtilities", "PerformanceMusic"],
            swiftSettings: swiftSettings
        ),
        .target(
            name: "PerformanceTestSupport",
            dependencies: ["PerformanceUtilities", "PerformanceSpeech"],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "PerformanceUtilitiesTests",
            dependencies: ["PerformanceUtilities", "PerformanceTestSupport"],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "PerformanceMusicTests",
            dependencies: ["PerformanceMusic", "PerformanceTestSupport"],
            resources: [.copy("Resources/ConnaughtSquareScore.md")],
            swiftSettings: swiftSettings
        ),
        .testTarget(
            name: "PerformanceSpeechTests",
            dependencies: ["PerformanceSpeech", "PerformanceTestSupport"],
            swiftSettings: swiftSettings
        ),
    ]
)
