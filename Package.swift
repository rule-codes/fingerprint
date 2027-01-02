// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "fingerprint",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Fingerprint", targets: ["Fingerprint"]),
        .library(name: "Fingerprint Test Support", targets: ["Fingerprint Test Support"]),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/byte", branch: "main")
    ],
    targets: [
        .target(
            name: "Fingerprint",
            dependencies: [
                .product(name: "Byte", package: "byte")
            ],
            path: "Sources/Fingerprint"
        ),

        .target(
            name: "Fingerprint Test Support",
            dependencies: [
                .target(name: "Fingerprint"),
                .product(name: "Byte Test Support", package: "byte"),
            ],
            path: "Tests/Support"
        ),
        .testTarget(
            name: "Fingerprint Tests",
            dependencies: [
                .target(name: "Fingerprint"),
                .target(name: "Fingerprint Test Support"),
                .product(name: "Byte", package: "byte"),
            ],
            path: "Tests/Fingerprint Tests"
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
