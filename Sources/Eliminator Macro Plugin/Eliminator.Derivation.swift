#if Syntax
    import Coproduct_Syntax
    import SwiftSyntax
    import SwiftSyntaxBuilder
    import Algebra_Shape_Macro_Support

    extension Eliminator {
        enum Derivation {}
    }

    extension Eliminator.Derivation {
        static func expansion(
            of declaration: EnumDeclSyntax,
            consuming: Bool = false,
            asynchronous: Bool = false,
            throwing: Bool = false
        ) -> [DeclSyntax] {
            expansion(
                Coproduct.Analysis(declaration),
                consuming: consuming,
                asynchronous: asynchronous,
                throwing: throwing
            )
        }

        static func expansion(
            _ analysis: Coproduct.Analysis,
            consuming: Bool = false,
            asynchronous: Bool = false,
            throwing: Bool = false
        ) -> [DeclSyntax] {
            do throws(Algebra.Shape.Failure) {
                return try derive(
                    analysis,
                    consuming: consuming,
                    asynchronous: asynchronous,
                    throwing: throwing
                )
            } catch {
                return [
                    DeclSyntax(
                        stringLiteral: "#error(\(String(reflecting: String(describing: error))))"
                    )
                ]
            }
        }

        private static func derive(
            _ analysis: Coproduct.Analysis,
            consuming: Bool,
            asynchronous: Bool,
            throwing: Bool
        ) throws(Algebra.Shape.Failure) -> [DeclSyntax] {
            do {
                guard analysis.cases.allSatisfy({ $0.conditions.isEmpty }) else {
                    throw Algebra.Shape.Failure("@Eliminator cannot derive handlers for a case inside #if")
                }
                let result = Algebra.Shape.Expression.variable(.init("Result"))
                let alternatives = try analysis.algebra
                guard case .product(let arrows) = alternatives.eliminator(returning: result) else {
                    throw Algebra.Shape.Failure("elimination must produce a product of handlers")
                }
                let convention = consuming ? "consuming" : "borrowing"
                let effects = (asynchronous ? " async" : "") + (throwing ? " throws" : "")
                let prefix = (throwing ? "try " : "") + (asynchronous ? "await " : "")
                let access = analysis.access.map { "\($0.name.text) " } ?? ""
                let interpreter = Algebra.Shape.Syntax.Interpretation(
                    atoms: Dictionary(
                        analysis.cases.map {
                            (Algebra.Shape.Atom($0.payload.trimmedDescription, scope: ["Swift"]), $0.payload)
                        },
                        uniquingKeysWith: { first, _ in first }
                    ),
                    variables: [.init("Result"): TypeSyntax(stringLiteral: "Result")]
                )
                var fields: [Algebra.Shape.Syntax.Record.Field] = []
                for (index, arrow) in arrows.enumerated() {
                    guard case .exponential(let domain, let codomain) = arrow else {
                        throw Algebra.Shape.Failure("expected handler arrow")
                    }
                    let item = analysis.cases[index]
                    let output = try interpreter.type(codomain).trimmedDescription
                    let input =
                        item.parameters.isEmpty ? "" : "\(convention) \(try interpreter.type(domain))"
                    let type = "(\(input))\(effects) -> \(output)"
                    fields.append(
                        .init(
                            alternatives.fields[index].name,
                            type: type,
                            argument: "@escaping " + type,
                            mutable: false
                        )
                    )
                }
                let record = try Algebra.Shape.Syntax.Record(fields)
                let stored = record.declarations(access: access).joined(separator: "\n")
                let initializer = try record.initializer(access: access)
                let branches = record.fields.enumerated().map { index, field in
                    let item = analysis.cases[index]
                    let argument =
                        item.parameters.isEmpty ? "" : item.expression(item.bindings("payload"))
                    return
                        "case \(item.pattern("payload")): return \(prefix)self.\(field.name)(\(argument))"
                }.joined(separator: "\n")

                return [
                    """
                    \(raw: access)struct Eliminator<Result: ~Copyable\(raw: asynchronous || consuming ? "" : " & ~Escapable")> {
                        \(raw: stored)

                        \(raw: initializer)

                        \(raw: asynchronous || consuming ? "" : "@_lifetime(borrow self, borrow value)")
                        \(raw: access)func callAsFunction(_ value: \(raw: convention) \(analysis.whole))\(raw: effects) -> Result {
                            \(raw: analysis.cases.isEmpty ? "" : "switch \(consuming ? "consume " : analysis.isCopyableSuppressed ? "" : "copy ")value {\n\(branches)\n}")
                        }
                    }
                    """
                ]
            } catch {
                throw Algebra.Shape.Failure(String(describing: error))
            }
        }
    }
#endif
