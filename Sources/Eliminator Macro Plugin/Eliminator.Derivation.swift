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
            let source: String
            do throws(Algebra.Shape.Failure) {
                source = try derive(
                    analysis,
                    consuming: consuming,
                    asynchronous: asynchronous,
                    throwing: throwing
                )
            } catch {
                source = "#error(\(String(reflecting: error.description)))"
            }
            return [DeclSyntax(stringLiteral: source)]
        }

        private static func derive(
            _ analysis: Coproduct.Analysis,
            consuming: Bool,
            asynchronous: Bool,
            throwing: Bool
        ) throws(Algebra.Shape.Failure) -> String {
            guard analysis.cases.allSatisfy({ $0.conditions.isEmpty }) else {
                throw Algebra.Shape.Failure("@Eliminator cannot derive handlers for a case inside #if")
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
            let record = try Algebra.Shape.Syntax.Record(
                analysis.cases.map { item in
                    let input = inputs(of: item, in: analysis).map {
                        let written = Algebra.Shape.Syntax.Expression($0, parameters: [])
                        let spelled = written.spelling(replacing: ["Self": whole])
                        return "\(convention) \(spelled)"
                    }.joined(separator: ", ")
                    let type = "(\(input))\(effects) -> \(carrier)"
                    return .init(item.name.text, type: type, argument: "@escaping " + type, mutable: false)
                }
            )
            let stored = record.declarations(access: access).joined(separator: "\n")
            let initializer = try record.initializer(access: access)
            let branches = analysis.cases.map { item in
                let bindings = item.bindings("payload")
                let argument =
                    item.parameters.isEmpty
                    ? ""
                    : separates(item, of: analysis)
                        ? bindings.joined(separator: ", ") : item.expression(bindings)
                return
                    "case \(item.pattern("payload")): return \(prefix)self.\(item.name.text)(\(argument))"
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
            guard !asynchronous && !consuming else { return eliminator(nonescapable: false) }
            return """
                #if hasFeature(Lifetimes)
                \(eliminator(nonescapable: true))
                #else
                \(eliminator(nonescapable: false))
                #endif
                """
        }

        private static func inputs(
            of item: Coproduct.Analysis.Case,
            in analysis: Coproduct.Analysis
        ) -> [TypeSyntax] {
            guard !item.parameters.isEmpty else { return [] }
            return separates(item, of: analysis) ? item.parameters.map(\.type) : [item.payload]
        }

        private static func separates(
            _ item: Coproduct.Analysis.Case,
            of analysis: Coproduct.Analysis
        ) -> Bool {
            analysis.isCopyableSuppressed && item.parameters.count > 1
        }
    }
#endif
