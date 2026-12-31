// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "amazon-smithy",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Amazon Smithy", targets: ["Amazon Smithy"]),
        .library(name: "Amazon Smithy OpenAPI", targets: ["Amazon Smithy OpenAPI"]),
        .library(name: "Amazon Smithy Command", targets: ["Amazon Smithy Command"]),
    ],
    traits: [
        .trait(
            name: "OpenAPI",
            description: "Amazon Smithy OpenAPI: a Smithy model as an OpenAPI description, from which a client is generated"
        ),
        .trait(
            name: "Command",
            description: "Amazon Smithy Command: the command that writes the OpenAPI description of a Smithy model",
            enabledTraits: ["OpenAPI"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/product", branch: "main", traits: ["Macro"]),
        .package(url: "https://github.com/rule-codes/amazon-publications", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-8259", branch: "main"),
        .package(
            url: "https://github.com/rule-codes/openapi",
            branch: "main",
            traits: [.trait(name: "Command", condition: .when(traits: ["Command"]))]
        ),
        .package(url: "https://github.com/rule-codes/version", branch: "main"),
        .package(url: "https://github.com/rule-codes/command", branch: "main"),
        .package(url: "https://github.com/rule-codes/file-system", branch: "main"),
    ],
    targets: [
        .target(
            name: "Amazon Smithy",
            dependencies: [
                .product(name: "Amazon", package: "amazon-publications"),
                .product(name: "IETF RFC 8259", package: "ietf-rfc-8259"),
                .product(name: "Version", package: "version"),
                .product(name: "Product Macro", package: "product"),
            ]
        ),
        .target(
            name: "Amazon Smithy OpenAPI",
            dependencies: [
                .target(name: "Amazon Smithy"),
                .product(name: "OpenAPI", package: "openapi"),
            ]
        ),
        .target(
            name: "Amazon Smithy Command",
            dependencies: [
                .target(name: "Amazon Smithy OpenAPI"),
                .product(name: "Command", package: "command", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "OpenAPI Interface Command", package: "openapi", condition: .when(traits: ["Command"])),
            ]
        ),
        .testTarget(
            name: "Amazon Smithy Tests",
            dependencies: [
                .target(name: "Amazon Smithy")
            ]
        ),
        .testTarget(
            name: "Amazon Smithy OpenAPI Tests",
            dependencies: [
                .target(name: "Amazon Smithy OpenAPI"),
                .product(name: "OpenAPI Interface", package: "openapi"),
            ]
        ),
        .testTarget(
            name: "Amazon Smithy Command Tests",
            dependencies: [
                .target(name: "Amazon Smithy Command"),
                .product(name: "Command", package: "command", condition: .when(traits: ["Command"])),
                .product(name: "File System", package: "file-system", condition: .when(traits: ["Command"])),
                .product(name: "File System Test Support", package: "file-system", condition: .when(traits: ["Command"])),
            ]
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
