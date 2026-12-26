#if Syntax
    public import SwiftSyntax
    public import Algebra_Shape_Syntax

    extension Coproduct {
        public struct Analysis: Sendable {
            public let declaration: EnumDeclSyntax?
            public let whole: TypeSyntax
            public let access: DeclModifierSyntax?
            public let cases: [Case]
            public let generic: TokenSyntax?
            public let isCopyableSuppressed: Bool

            public init(_ declaration: EnumDeclSyntax, lexicalContext: [Syntax] = []) {
                self.init(
                    declaration: declaration,
                    whole: TypeSyntax(IdentifierTypeSyntax(name: declaration.name.withoutTrivia)),
                    access: Algebra.Shape.Syntax.Access.modifier(of: declaration, lexicalContext: lexicalContext),
                    cases: Self.cases(in: declaration.memberBlock.members, under: []),
                    generic: Self.unconstrainedParameter(of: declaration),
                    isCopyableSuppressed: Self.suppressesCopyable(declaration)
                )
            }

            public init(
                whole: TypeSyntax,
                access: DeclModifierSyntax?,
                cases: [EnumCaseElementSyntax],
                generic: TokenSyntax?,
                isCopyableSuppressed: Bool = false
            ) {
                self.declaration = nil
                self.whole = whole
                self.access = access
                self.cases = cases.map { Case($0) }
                self.generic = generic
                self.isCopyableSuppressed = isCopyableSuppressed
            }

            private init(
                declaration: EnumDeclSyntax?,
                whole: TypeSyntax,
                access: DeclModifierSyntax?,
                cases: [Case],
                generic: TokenSyntax?,
                isCopyableSuppressed: Bool
            ) {
                self.declaration = declaration
                self.whole = whole
                self.access = access
                self.cases = cases
                self.generic = generic
                self.isCopyableSuppressed = isCopyableSuppressed
            }
        }
    }

    extension Coproduct.Analysis {
        public var isSingleCase: Bool {
            cases.count == 1 && cases[0].conditions.isEmpty
        }

        private static func cases(
            in members: MemberBlockItemListSyntax,
            under conditions: [Case.Condition]
        ) -> [Case] {
            members.flatMap { member -> [Case] in
                if let declaration = member.decl.as(EnumCaseDeclSyntax.self) {
                    return declaration.elements.map { Case($0, conditions: conditions) }
                }
                guard let configuration = member.decl.as(IfConfigDeclSyntax.self) else { return [] }
                var excluded: [Case.Condition] = []
                return configuration.clauses.flatMap { clause -> [Case] in
                    var clauseConditions = conditions + excluded
                    if let expression = clause.condition {
                        clauseConditions.append(.init(expression, holds: true))
                        excluded.append(.init(expression, holds: false))
                    }
                    guard case .decls(let nested) = clause.elements else { return [] }
                    return cases(in: nested, under: clauseConditions)
                }
            }
        }

        public var algebra: Algebra.Shape.Record {
            get throws(Algebra.Shape.Failure) {
                do {
                    return try Algebra.Shape.Record(
                        cases.map {
                            .init($0.name.text, Algebra.Shape.Syntax.Expression($0.payload, parameters: []).algebra)
                        }
                    )
                } catch {
                    throw Algebra.Shape.Failure(String(describing: error))
                }
            }
        }

        private static func suppressesCopyable(
            _ declaration: EnumDeclSyntax
        ) -> Bool {
            declaration.inheritanceClause?.inheritedTypes.contains { suppressesCopyable($0.type) } ?? false
        }

        private static func suppressesCopyable(_ type: TypeSyntax) -> Bool {
            if let composition = type.as(CompositionTypeSyntax.self) {
                return composition.elements.contains { suppressesCopyable($0.type) }
            }
            guard let suppressed = type.as(SuppressedTypeSyntax.self) else { return false }
            let spelling = suppressed.type.trimmedDescription
            return spelling == "Copyable" || spelling == "Swift.Copyable" || spelling == "Swift::Copyable"
        }

        private static func unconstrainedParameter(
            of declaration: EnumDeclSyntax
        ) -> TokenSyntax? {
            guard
                declaration.genericWhereClause == nil,
                let parameters = declaration.genericParameterClause?.parameters,
                parameters.count == 1,
                let parameter = parameters.first,
                parameter.attributes.isEmpty,
                parameter.specifier == nil,
                parameter.colon == nil,
                parameter.inheritedType == nil
            else { return nil }
            return parameter.name.withoutTrivia
        }
    }

    extension Coproduct.Analysis: Swift.Equatable {}
    extension Coproduct.Analysis: Swift.Hashable {}
#endif
