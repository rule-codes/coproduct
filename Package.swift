// swift-tools-version: 6.4

import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "coproduct",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "Coproduct", targets: ["Coproduct"]),
        .library(
            name: "Coproduct Foundation Integration",
            targets: ["Coproduct Foundation Integration"]
        ),
        .library(name: "Coproduct Test Support", targets: ["Coproduct Test Support"]),
        .library(name: "Coproduct Syntax", targets: ["Coproduct Syntax"]),
        .library(name: "Eliminator Macro", targets: ["Eliminator Macro"]),
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/algebra", branch: "main"),
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "604.0.0"..<"605.0.0"),
    ],
    targets: [
        .target(
            name: "Coproduct",
            dependencies: [],
            path: "Sources/Coproduct"
        ),

        .target(
            name: "Coproduct Foundation Integration",
            dependencies: [
                .target(name: "Coproduct")
            ],
            path: "Sources/Coproduct Foundation Integration"
        ),
        .target(
            name: "Coproduct Test Support",
            dependencies: [
                .target(name: "Coproduct")
            ],
            path: "Tests/Support"
        ),
        .testTarget(
            name: "Coproduct Tests",
            dependencies: [
                .target(name: "Coproduct"),
                .target(name: "Coproduct Test Support"),
            ],
            path: "Tests/Coproduct Tests"
        ),
        .target(
            name: "Coproduct Syntax",
            dependencies: [
                .product(name: "Type Algebra Syntax", package: "algebra"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
            ]
        ),
        .testTarget(
            name: "Coproduct Macro Tests",
            dependencies: [
                .target(name: "Coproduct Syntax"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
            ]
        ),
        .target(
            name: "Eliminator Macro Core",
            dependencies: [
                .product(name: "Type Algebra Syntax", package: "algebra"),
                .target(name: "Coproduct Syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
            ]
        ),
        .macro(
            name: "Eliminator Macro Plugin",
            dependencies: [
                .target(name: "Eliminator Macro Core"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
            ]
        ),
        .target(
            name: "Eliminator Macro",
            dependencies: [.target(name: "Eliminator Macro Plugin")]
        ),
        .testTarget(
            name: "Eliminator Macro Tests",
            dependencies: [
                .target(name: "Eliminator Macro"),
                .target(name: "Eliminator Macro Plugin"),
                .product(name: "SwiftSyntaxMacroExpansion", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacrosGenericTestSupport", package: "swift-syntax"),
            ],
            resources: [.copy("Fixtures")],
            swiftSettings: [.enableExperimentalFeature("MoveOnlyTuples")]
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
