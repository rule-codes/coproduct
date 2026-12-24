#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Coproduct_Syntax
    import SwiftSyntax
    import Testing

    extension Allocations {
        static let coproductParameter: TokenSyntax = .identifier("Value")

        static let coproductElement = EnumCaseElementSyntax(
            name: .identifier("labeled"),
            parameterClause: EnumCaseParameterClauseSyntax(
                parameters: EnumCaseParameterListSyntax([
                    EnumCaseParameterSyntax(
                        firstName: .identifier("code"),
                        colon: .colonToken(),
                        type: TypeSyntax(IdentifierTypeSyntax(name: .identifier("Value"))),
                        trailingComma: .commaToken()
                    ),
                    EnumCaseParameterSyntax(
                        type: TypeSyntax(IdentifierTypeSyntax(name: .identifier("Int")))
                    ),
                ])
            )
        )

        static let coproductDirectElement = EnumCaseElementSyntax(
            name: .identifier("value"),
            parameterClause: EnumCaseParameterClauseSyntax(
                parameters: EnumCaseParameterListSyntax([
                    EnumCaseParameterSyntax(
                        type: TypeSyntax(IdentifierTypeSyntax(name: .identifier("Value")))
                    )
                ])
            )
        )

        static let coproductDeclaration = EnumDeclSyntax(
            name: .identifier("Choice"),
            genericParameterClause: GenericParameterClauseSyntax(
                parameters: GenericParameterListSyntax([
                    GenericParameterSyntax(name: .identifier("Value"))
                ])
            ),
            memberBlock: MemberBlockSyntax(
                members: MemberBlockItemListSyntax([
                    MemberBlockItemSyntax(
                        decl: EnumCaseDeclSyntax(
                            elements: EnumCaseElementListSyntax([Self.coproductDirectElement])
                        )
                    )
                ])
            )
        )

        static var coproductCase: Coproduct.Analysis.Case {
            Coproduct.Analysis.Case(
                Self.coproductElement,
                conditions: [
                    Coproduct.Analysis.Case.Condition(
                        ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("DEBUG"))),
                        holds: false
                    )
                ]
            )
        }

        static var coproductAnalysis: Coproduct.Analysis { Coproduct.Analysis(Self.coproductDeclaration) }

        static let coproductWhole = TypeSyntax(IdentifierTypeSyntax(name: .identifier("Choice")))

        static let coproductCases = [Self.coproductDirectElement]

        static let coproductValues = ["first", "second"]

        @Test(.timeLimit(.minutes(1)))
        func `Coproduct.Analysis.Case.Condition.init(_:holds:)`() {
            let expression = ExprSyntax(DeclReferenceExprSyntax(baseName: .identifier("DEBUG")))
            Self.record("Coproduct.Analysis.Case.Condition.init(_:holds:)", expected: 0) {
                Benchmark.consume(Coproduct.Analysis.Case.Condition(expression, holds: true))
            }
        }

        @Test
        func `Coproduct.Analysis.Case.init(_:conditions:)`() {
            Self.record("Coproduct.Analysis.Case.init(_:conditions:)", expected: 93) {
                Benchmark.consume(Coproduct.Analysis.Case(Self.coproductElement, conditions: []))
            }
        }

        @Test
        func `Coproduct.Analysis.init(_:lexicalContext:)`() {
            Self.record("Coproduct.Analysis.init(_:lexicalContext:)", expected: 14) {
                Benchmark.consume(Coproduct.Analysis(Self.coproductDeclaration))
            }
        }

        @Test
        func `Coproduct.Analysis.init(whole:access:cases:generic:isCopyableSuppressed:)`() {
            Self.record("Coproduct.Analysis.init(whole:access:cases:generic:isCopyableSuppressed:)", expected: 2) {
                Benchmark.consume(
                    Coproduct.Analysis(
                        whole: Self.coproductWhole,
                        access: nil,
                        cases: Self.coproductCases,
                        generic: Self.coproductParameter,
                        isCopyableSuppressed: false
                    )
                )
            }
        }

        @Test
        func `Coproduct.Analysis.isSingleCase`() {
            let analysis = Self.coproductAnalysis
            Self.record("Coproduct.Analysis.isSingleCase", expected: 0) {
                Benchmark.consume(analysis.isSingleCase)
            }
        }

        @Test
        func `Coproduct.Analysis.algebra`() {
            let analysis = Self.coproductAnalysis
            Self.record("Coproduct.Analysis.algebra", expected: 39) {
                do { Benchmark.consume(try analysis.algebra) } catch {}
            }
        }

        @Test
        func `Coproduct.Analysis.Case.isDirectReference(to:)`() {
            let value = Self.coproductCase
            Self.record("Coproduct.Analysis.Case.isDirectReference(to:)", expected: 0) {
                Benchmark.consume(value.isDirectReference(to: Self.coproductParameter))
            }
        }

        @Test
        func `Coproduct.Analysis.Case.references(_:)`() {
            let value = Self.coproductCase
            Self.record("Coproduct.Analysis.Case.references(_:)", expected: 3) {
                Benchmark.consume(value.references(Self.coproductParameter))
            }
        }

        @Test
        func `Coproduct.Analysis.Case.condition`() {
            let value = Self.coproductCase
            Self.record("Coproduct.Analysis.Case.condition", expected: 29) {
                Benchmark.consume(value.condition)
            }
        }

        @Test
        func `Coproduct.Analysis.Case.conditional(_:)`() {
            let value = Self.coproductCase
            Self.record("Coproduct.Analysis.Case.conditional(_:)", expected: 31) {
                Benchmark.consume(value.conditional("let x = 1"))
            }
        }

        @Test
        func `Coproduct.Analysis.Case.bindings(_:)`() {
            let value = Self.coproductCase
            Self.record("Coproduct.Analysis.Case.bindings(_:)", expected: 1) {
                Benchmark.consume(value.bindings("value"))
            }
        }

        @Test
        func `Coproduct.Analysis.Case.pattern(_:)`() {
            let value = Self.coproductCase
            Self.record("Coproduct.Analysis.Case.pattern(_:)", expected: 2) {
                Benchmark.consume(value.pattern("value"))
            }
        }

        @Test
        func `Coproduct.Analysis.Case.arguments(_:)`() {
            let value = Self.coproductCase
            Self.record("Coproduct.Analysis.Case.arguments(_:)", expected: 2) {
                Benchmark.consume(value.arguments(Self.coproductValues))
            }
        }

        @Test
        func `Coproduct.Analysis.Case.expression(_:)`() {
            let value = Self.coproductCase
            Self.record("Coproduct.Analysis.Case.expression(_:)", expected: 3) {
                Benchmark.consume(value.expression(Self.coproductValues))
            }
        }
    }
#endif
