#if Syntax
    import Coproduct_Syntax
    import SwiftParser
    import SwiftSyntax
    import Testing

    @Test
    func `analysis preserves payload syntax and finds semantic generic references`() throws {
        let source = Parser.parse(
            source: """
                private enum Choice<Value> {
                    case value(payload: Value)
                    case retained([Value])
                    case qualified(Qualified.Value)
                    case labeled(code: Int, note: String)
                }
                """
        )
        let declaration = try #require(
            source.statements.first?.item.as(EnumDeclSyntax.self)
        )
        let analysis = Coproduct.Analysis(declaration)
        let parameter = try #require(analysis.generic)

        #expect(analysis.access?.name.tokenKind == .keyword(.fileprivate))
        #expect(
            analysis.cases.map(\.name.text) == [
                "value", "retained", "qualified", "labeled",
            ]
        )
        #expect(analysis.cases[0].isDirectReference(to: parameter))
        #expect(analysis.cases[1].references(parameter))
        #expect(!analysis.cases[2].references(parameter))
        #expect(
            analysis.cases[3].payload.trimmedDescription
                == "(code: Int, note: String)"
        )
    }

    @Test
    func `analysis finds the cases inside conditional compilation blocks with their conditions`() throws {
        let source = Parser.parse(
            source: """
                enum Choice {
                    case always
                    #if canImport(SwiftUI)
                    case view(Int)
                    #if DEBUG
                    case debugView
                    #endif
                    #elseif os(Linux)
                    case linux
                    #else
                    case other
                    #endif
                }
                """
        )
        let declaration = try #require(
            source.statements.first?.item.as(EnumDeclSyntax.self)
        )
        let analysis = Coproduct.Analysis(declaration)

        #expect(
            analysis.cases.map(\.name.text) == ["always", "view", "debugView", "linux", "other"]
        )
        #expect(
            analysis.cases.map(\.condition) == [
                nil,
                "(canImport(SwiftUI))",
                "(canImport(SwiftUI)) && (DEBUG)",
                "!(canImport(SwiftUI)) && (os(Linux))",
                "!(canImport(SwiftUI)) && !(os(Linux))",
            ]
        )
        #expect(!analysis.isSingleCase)
        #expect(analysis.cases[0].conditional("x") == "x")
        #expect(analysis.cases[2].conditional("x") == "#if (canImport(SwiftUI)) && (DEBUG)\nx\n#endif")
    }
#endif

#if Syntax
    @Suite
    struct `Analysis Tests` {
        private static func analysis(_ source: String) throws -> Coproduct.Analysis {
            let parsed = Parser.parse(source: source)
            return Coproduct.Analysis(try #require(parsed.statements.first?.item.as(EnumDeclSyntax.self)))
        }

        @Test
        func `a generic parameter is reported only for one parameter without a constraint, attribute or where clause`() throws {
            #expect(try Self.analysis("enum Choice<Value> { case a }").generic?.text == "Value")
            #expect(try Self.analysis("enum Choice { case a }").generic == nil)
            #expect(try Self.analysis("enum Choice<A, B> { case a }").generic == nil)
            #expect(try Self.analysis("enum Choice<Value: Hashable> { case a }").generic == nil)
            #expect(try Self.analysis("enum Choice<Value> where Value: Hashable { case a }").generic == nil)
            #expect(try Self.analysis("enum Choice<each Value> { case a }").generic == nil)
            #expect(try Self.analysis("enum Choice<@Marked Value> { case a }").generic == nil)
        }

        @Test
        func `a direct reference is only a single payload that is the bare parameter`() throws {
            let analysis = try Self.analysis(
                "enum Choice<Value> { case bare(Value); case list([Value]); case pair(Value, Value); case nested(Value.Element) }"
            )
            let parameter = try #require(analysis.generic)

            #expect(analysis.cases.map { $0.isDirectReference(to: parameter) } == [true, false, false, false])
            #expect(analysis.cases.map { $0.references(parameter) } == [true, true, true, true])
        }

        @Test
        func `a case's payload is Void, its one type, or a tuple labelled by first name, else second name`() throws {
            let analysis = try Self.analysis(
                "enum Choice { case none; case one(Int); case several(Int, code: Int, _ note: String) }"
            )

            #expect(
                analysis.cases.map(\.payload.trimmedDescription) == [
                    "Void", "Int", "(Int, code: Int, note: String)",
                ]
            )
        }
    }
#endif
