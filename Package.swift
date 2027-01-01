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
        .library(name: "Coproduct Syntax", targets: ["Coproduct Syntax"]),
        .library(name: "Coproduct Eliminator", targets: ["Coproduct Eliminator"]),
    ],
    traits: [
        .trait(
            name: "Syntax",
            description: "Coproduct Syntax and the Eliminator macro, which take swift-syntax and algebra"
        )
    ],
    dependencies: [
        .package(url: "https://github.com/rule-codes/compiler", branch: "main"),
        .package(url: "https://github.com/rule-codes/algebra", branch: "main", traits: [.defaults, "Syntax"]),
        .package(url: "https://github.com/swiftlang/swift-syntax.git", "604.0.0"..<"605.0.0"),
        .package(url: "https://github.com/rule-codes/standard-library-extensions", branch: "main"),
    ],
    targets: [
        .target(
            name: "Coproduct",
            dependencies: [],
            path: "Sources/Coproduct"
        ),
        .testTarget(
            name: "Coproduct Tests",
            dependencies: [
                .target(name: "Coproduct")
            ],
            path: "Tests/Coproduct Tests"
        ),
        .target(
            name: "Coproduct Syntax",
            dependencies: [
                .product(name: "Algebra Shape Syntax", package: "algebra", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
            ]
        ),
        .testTarget(
            name: "Coproduct Syntax Tests",
            dependencies: [
                .target(name: "Coproduct Syntax"),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
            ]
        ),
        .macro(
            name: "Eliminator Macro Plugin",
            dependencies: [
                .product(name: "Algebra Shape Syntax", package: "algebra", condition: .when(traits: ["Syntax"])),
                .target(name: "Coproduct Syntax"),
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
            ]
        ),
        .target(
            name: "Coproduct Eliminator",
            dependencies: [.target(name: "Eliminator Macro Plugin")]
        ),
        .testTarget(
            name: "Coproduct Eliminator Tests",
            dependencies: [
                .target(name: "Coproduct Eliminator"),
                .target(name: "Eliminator Macro Plugin"),
                .product(name: "SwiftParser", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntax", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntaxMacroExpansion", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "SwiftSyntaxMacrosGenericTestSupport", package: "swift-syntax", condition: .when(traits: ["Syntax"])),
                .product(name: "Compiler Test Support", package: "compiler", condition: .when(traits: ["Syntax"])),
                .product(name: "Standard Library Extensions Test Support", package: "standard-library-extensions", condition: .when(traits: ["Syntax"])),
            ],
            resources: [.copy("Fixtures")]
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
