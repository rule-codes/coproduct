#if Syntax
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
            asynchronous: Bool = false
        ) throws -> [String] {
            let parsed = Parser.parse(source: source)
            let declaration = try #require(parsed.statements.first?.item.as(EnumDeclSyntax.self))
            return Eliminator.Derivation.expansion(of: declaration, consuming: consuming, asynchronous: asynchronous)
                .map(\.trimmedDescription)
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
                try Self.expansion("\(access)enum Choice { case a }")[0].prefix(while: { $0 != "<" })
            }

            #expect(
                prefixes == [
                    "public struct Eliminator", "package struct Eliminator", "fileprivate struct Eliminator",
                    "fileprivate struct Eliminator", "struct Eliminator", "struct Eliminator",
                ]
            )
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
