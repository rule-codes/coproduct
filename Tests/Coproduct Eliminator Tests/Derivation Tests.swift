#if Syntax
    import Foundation
    import SwiftParser
    import SwiftSyntax
    import SwiftSyntaxMacroExpansion
    import SwiftSyntaxMacrosGenericTestSupport
    import Testing

    @testable import Eliminator_Macro_Plugin

    @Suite
    struct `Derivation Tests` {
        private static func expansion(
            _ source: String,
            consuming: Bool = false,
            asynchronous: Bool = false,
            lexicalContext: [Syntax] = []
        ) throws -> [String] {
            let parsed = Parser.parse(source: source)
            let declaration = try #require(parsed.statements.first?.item.as(EnumDeclSyntax.self))
            return Eliminator.Derivation.expansion(
                of: declaration,
                lexicalContext: lexicalContext,
                consuming: consuming,
                asynchronous: asynchronous
            ).map(\.trimmedDescription)
        }

        @Test
        func `a nonescapable result is allowed only without consuming and asynchronous`() throws {
            let borrowed = try Self.expansion("enum Choice { case a(Int) }")
            let consumed = try Self.expansion("enum Choice { case a(Int) }", consuming: true)
            let awaited = try Self.expansion("enum Choice { case a(Int) }", asynchronous: true)

            #expect(borrowed[0].contains("struct Eliminator<Result: ~Copyable & ~Escapable>"))
            #expect(borrowed[0].contains("@_lifetime(borrow self, borrow value)"))
            for restricted in [consumed[0], awaited[0]] {
                #expect(restricted.contains("struct Eliminator<Result: ~Copyable>"))
                #expect(!restricted.contains("@_lifetime"))
            }
        }

        @Test
        func `the eliminator takes the enum's access, and a private enum yields fileprivate`() throws {
            let prefixes = try ["public ", "package ", "fileprivate ", "private ", "internal ", ""].map { access in
                Set(
                    try Self.expansion("\(access)enum Choice { case a }")[0].split(separator: "\n")
                        .filter { $0.contains("struct Eliminator<") }
                        .map { $0.prefix(while: { $0 != "<" }).drop(while: \.isWhitespace) }
                )
            }

            #expect(
                prefixes == [
                    ["public struct Eliminator"], ["package struct Eliminator"], ["fileprivate struct Eliminator"],
                    ["fileprivate struct Eliminator"], ["struct Eliminator"], ["struct Eliminator"],
                ]
            )
        }

        @Test
        func `a client without Lifetimes gets an eliminator whose result escapes`() throws {
            let expansion = try Self.expansion("enum Choice { case a(Int) }")[0]
            let branches = expansion.components(separatedBy: "#else")

            #expect(expansion.hasPrefix("#if hasFeature(Lifetimes)"))
            try #require(branches.count == 2)
            #expect(!branches[1].contains("~Escapable"))
            #expect(!branches[1].contains("@_lifetime"))
        }

        @Test
        func `an enum in an extension takes the access of the extension`() throws {
            let extended = Parser.parse(source: "public extension Int {}")
            let context = [Syntax(try #require(extended.statements.first?.item.as(ExtensionDeclSyntax.self)))]
            let inherited = try Self.expansion("enum Choice { case a }", lexicalContext: context)[0]
            let written = try Self.expansion("internal enum Choice { case a }", lexicalContext: context)[0]

            #expect(inherited.contains("public struct Eliminator<"))
            #expect(inherited.contains("public init("))
            #expect(!written.contains("public"))
        }

        @Test(arguments: [
            "enum Eliminator { case a }", "enum Choice { case a(Eliminator) }",
            "enum Choice<Eliminator> { case a(Eliminator) }",
        ])
        func `a type that the generated name would hide is refused with the reason`(_ source: String) throws {
            let expansion = try Self.expansion(source)

            #expect(expansion[0].hasPrefix("#error("))
            #expect(expansion[0].contains("named `Eliminator`"))
        }

        @Test(arguments: [
            "enum Choice { case a(\nInt // the count\n) }",
            "enum Choice // the states\n{ case a(Int) }",
            "enum Choice { case a(x: Int, // first\ny: Int /* second */\n) }",
        ])
        func `a comment in a payload or before the brace stays out of the expansion`(_ source: String) throws {
            let expansion = try Self.expansion(source)[0]

            #expect(!expansion.contains("//"))
            #expect(!expansion.contains("/*"))
        }

        @Test
        func `cases that cannot be read as a type algebra expand to an error with the reason`() throws {
            let duplicated = try Self.expansion("enum Choice { case a; case a(Int) }")
            let conditional = try Self.expansion("enum Choice {\n#if DEBUG\ncase a\n#endif\n}")

            #expect(duplicated.count == 1)
            #expect(duplicated[0].hasPrefix("#error("))
            #expect(duplicated[0].contains("record labels must be unique"))
            #expect(conditional[0].hasPrefix("#error("))
            #expect(conditional[0].contains("inside #if"))
        }

        @Test
        func `an option that is not a Boolean literal is diagnosed`() {
            assertMacroExpansion(
                """
                @Eliminator(consuming: flag)
                enum Choice {
                    case a
                }
                """,
                expandedSource: """
                    enum Choice {
                        case a
                    }
                    """,
                diagnostics: [
                    DiagnosticSpec(
                        message: "@Eliminator requires literal Boolean effect and ownership choices",
                        line: 1,
                        column: 1
                    )
                ],
                macroSpecs: ["Eliminator": MacroSpec(type: Eliminator_Macro_Plugin::Macro.self)],
                failureHandler: { failure in
                    Issue.record(Comment(rawValue: failure.message))
                }
            )
        }
    }
#endif
