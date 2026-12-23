#if Syntax
    import Coproduct_Syntax
    import SwiftSyntax
    import SwiftSyntaxBuilder
    import Algebra_Shape_Syntax

    extension Eliminator {
        enum Derivation {}
    }

    extension Eliminator.Derivation {
        static func expansion(
            of declaration: EnumDeclSyntax,
            lexicalContext: [Syntax] = [],
            consuming: Bool = false,
            asynchronous: Bool = false,
            throwing: Bool = false
        ) -> [DeclSyntax] {
            expansion(
                Coproduct.Analysis(declaration, lexicalContext: lexicalContext),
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
                let whole = analysis.whole.trimmedDescription
                let shadowed = ([analysis.whole] + analysis.cases.map(\.payload)).contains { type in
                    !Algebra.Shape.Syntax.Expression.references(in: type, parameters: ["Eliminator"]).isEmpty
                }
                guard !shadowed else {
                    throw Algebra.Shape.Failure(
                        "@Eliminator cannot derive for an enum that is named `Eliminator` or carries a type of that name, which the generated type takes"
                    )
                }
                let carrier =
                    analysis.declaration.map { Algebra.Shape.Syntax.Member.unused("Result", in: $0) } ?? "Result"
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
                    variables: [.init("Result"): TypeSyntax(stringLiteral: carrier)]
                )
                var fields: [Algebra.Shape.Syntax.Record.Field] = []
                for (index, arrow) in arrows.enumerated() {
                    guard case .exponential(let domain, let codomain) = arrow else {
                        throw Algebra.Shape.Failure("expected handler arrow")
                    }
                    let item = analysis.cases[index]
                    let output = try interpreter.type(codomain).trimmedDescription
                    let inputs: [TypeSyntax] =
                        item.parameters.isEmpty
                        ? []
                        : separates(item, of: analysis)
                            ? item.parameters.map(\.type) : [try interpreter.type(domain)]
                    let input = inputs.map {
                        let spelled = Algebra.Shape.Syntax.Expression.constant($0).spelling(replacing: ["Self": whole])
                        return "\(convention) \(spelled)"
                    }.joined(separator: ", ")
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
                    let bindings = item.bindings("payload")
                    let argument =
                        item.parameters.isEmpty
                        ? ""
                        : separates(item, of: analysis)
                            ? bindings.joined(separator: ", ") : item.expression(bindings)
                    return
                        "case \(item.pattern("payload")): return \(prefix)self.\(field.name)(\(argument))"
                }.joined(separator: "\n")

                let subject =
                    analysis.cases.isEmpty
                    ? ""
                    : "switch \(consuming ? "consume " : analysis.isCopyableSuppressed ? "" : "copy ")value {\n\(branches)\n}"
                func eliminator(nonescapable: Bool) -> String {
                    """
                    \(access)struct Eliminator<\(carrier): ~Copyable\(nonescapable ? " & ~Escapable" : "")> {
                        \(stored)

                        \(initializer)

                        \(nonescapable ? "@_lifetime(borrow self, borrow value)" : "")
                        \(access)func callAsFunction(_ value: \(convention) \(whole))\(effects) -> \(carrier) {
                            \(subject)
                        }
                    }
                    """
                }
                guard !asynchronous && !consuming else {
                    return [DeclSyntax(stringLiteral: eliminator(nonescapable: false))]
                }
                return [
                    DeclSyntax(
                        stringLiteral: """
                            #if hasFeature(Lifetimes)
                            \(eliminator(nonescapable: true))
                            #else
                            \(eliminator(nonescapable: false))
                            #endif
                            """
                    )
                ]
            } catch {
                throw Algebra.Shape.Failure(String(describing: error))
            }
        }

        private static func separates(
            _ item: Coproduct.Analysis.Case,
            of analysis: Coproduct.Analysis
        ) -> Bool {
            analysis.isCopyableSuppressed && item.parameters.count > 1
        }
    }
#endif
