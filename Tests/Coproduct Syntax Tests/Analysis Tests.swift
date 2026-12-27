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

        @Test
        func `values are written as the arguments of a case and as its payload`() throws {
            let cases = try Self.analysis(
                "enum Choice { case none; case one(code: Int); case several(Int, code: Int, _ note: String) }"
            ).cases

            #expect(cases[0].arguments([]).isEmpty)
            #expect(cases[1].arguments(["a"]) == "code: a")
            #expect(cases[2].arguments(["a", "b", "c"]) == "a, code: b, c")
            #expect(cases[0].expression([]) == "()")
            #expect(cases[1].expression(["a"]) == "a")
            #expect(cases[2].expression(["a", "b", "c"]) == "(a, code: b, note: c)")
        }

        @Test
        func `a case is matched by a pattern that binds each of its values by the stem and its place`() throws {
            let cases = try Self.analysis("enum Choice { case none; case several(Int, code: Int) }").cases

            #expect(cases[0].bindings().isEmpty)
            #expect(cases[0].pattern() == ".none")
            #expect(cases[1].bindings("payload") == ["payload0", "payload1"])
            #expect(cases[1].pattern("payload") == "let .several(payload0, payload1)")
        }

        @Test
        func `a label is written without backticks where a label needs none`() throws {
            let item = try Self.analysis("enum Choice { case labels(`let`: Int, `self`: Int, code: Int) }").cases[0]

            #expect(item.arguments(["a", "b", "c"]) == "let: a, `self`: b, code: c")
            #expect(item.expression(["a", "b", "c"]) == "(let: a, `self`: b, code: c)")
        }

        @Test
        func `names and payloads carry no space or comment of the source, before or after them`() throws {
            let analysis = try Self.analysis(
                "enum Choice /* states */ { case\none /* first */ (\nInt), two(Int /* count */) }"
            )

            #expect(analysis.whole.description == "Choice")
            #expect(analysis.cases.map(\.name.description) == ["one", "two"])
            #expect(analysis.cases.map(\.payload.description) == ["Int", "Int"])
        }

        @Test
        func `members that are no case, and conditional blocks without one, add no case`() throws {
            let analysis = try Self.analysis(
                """
                enum Choice {
                    case one
                    static let count = 1
                    func act() {}
                    #if DEBUG
                    #else
                    var isOther: Bool { false }
                    #endif
                }
                """
            )

            #expect(analysis.cases.map(\.name.text) == ["one"])
            #expect(analysis.isSingleCase)
        }

        @Test
        func `a conditional block built without members adds no case`() throws {
            let declaration = EnumDeclSyntax(
                name: .identifier("Choice"),
                memberBlock: MemberBlockSyntax(
                    members: [
                        MemberBlockItemSyntax(
                            decl: IfConfigDeclSyntax(
                                clauses: [
                                    IfConfigClauseSyntax(
                                        poundKeyword: .poundIfToken(),
                                        condition: ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("DEBUG")))
                                    )
                                ]
                            )
                        )
                    ]
                )
            )

            #expect(Coproduct.Analysis(declaration).cases.isEmpty)
        }

        @Test
        func `an enum has a single case only when it has one and no condition stands over it`() throws {
            #expect(try Self.analysis("enum Choice { case one(Int) }").isSingleCase)
            #expect(try !Self.analysis("enum Choice { case one, two }").isSingleCase)
            #expect(try !Self.analysis("enum Choice {\n#if DEBUG\ncase one\n#endif\n}").isSingleCase)
        }

        @Test
        func `only a written ~Copyable suppresses Copyable`() throws {
            #expect(try Self.analysis("enum Choice: ~Copyable { case one }").isCopyableSuppressed)
            #expect(try Self.analysis("enum Choice: Hashable, ~Copyable { case one }").isCopyableSuppressed)
            #expect(try Self.analysis("enum Choice: ~Copyable & ~Escapable { case one }").isCopyableSuppressed)
            #expect(try Self.analysis("enum Choice: ~Swift.Copyable { case one }").isCopyableSuppressed)
            #expect(try !Self.analysis("enum Choice: ~Escapable { case one }").isCopyableSuppressed)
            #expect(try !Self.analysis("enum Choice: Hashable { case one }").isCopyableSuppressed)
        }

        @Test
        func `an analysis of given cases keeps them, without a declaration`() throws {
            let given = try Self.analysis("enum Choice<Value> { case one(Value), two }")
            let analysis = Coproduct.Analysis(
                whole: given.whole,
                access: nil,
                cases: given.cases.map(\.element),
                generic: given.generic
            )
            #expect(analysis.declaration == nil)
            #expect(analysis.whole.trimmedDescription == "Choice")
            #expect(analysis.cases.map(\.name.text) == ["one", "two"])
            #expect(analysis.cases.allSatisfy { $0.conditions.isEmpty })
            #expect(!analysis.isCopyableSuppressed)
        }
    }
#endif
