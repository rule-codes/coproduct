#if Syntax
    public import SwiftSyntax
    public import Algebra_Shape_Macro_Support

    extension Coproduct {
        public struct Analysis {
            public struct Case {
                public let element: EnumCaseElementSyntax
                public let name: TokenSyntax
                public let parameters: [EnumCaseParameterSyntax]
                public let payload: TypeSyntax
                public let conditions: [Condition]

                public init(
                    _ element: EnumCaseElementSyntax,
                    conditions: [Condition] = []
                ) {
                    self.element = element
                    self.conditions = conditions
                    name = element.name
                    parameters =
                        element.parameterClause.map {
                            Array($0.parameters)
                        } ?? []
                    payload = Self.payload(of: parameters)
                }
            }

            public let declaration: EnumDeclSyntax?
            public let whole: TypeSyntax
            public let access: DeclModifierSyntax?
            public let cases: [Case]
            public let generic: TokenSyntax?

            @available(*, deprecated, renamed: "generic")
            public var genericParameter: TokenSyntax? { generic }

            public let isCopyableSuppressed: Bool

            public init(_ declaration: EnumDeclSyntax) {
                self.init(
                    declaration: declaration,
                    whole: TypeSyntax(IdentifierTypeSyntax(name: declaration.name)),
                    access: Self.access(of: declaration),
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

            @available(*, deprecated, renamed: "init(whole:access:cases:generic:)")
            public init(
                whole: TypeSyntax,
                access: DeclModifierSyntax?,
                cases: [EnumCaseElementSyntax],
                genericParameter: TokenSyntax?
            ) {
                self.init(whole: whole, access: access, cases: cases, generic: genericParameter)
            }

            @available(*, deprecated, renamed: "init(whole:access:cases:generic:isCopyableSuppressed:)")
            public init(
                whole: TypeSyntax,
                access: DeclModifierSyntax?,
                cases: [EnumCaseElementSyntax],
                genericParameter: TokenSyntax?,
                isCopyableSuppressed: Bool
            ) {
                self.init(
                    whole: whole,
                    access: access,
                    cases: cases,
                    generic: genericParameter,
                    isCopyableSuppressed: isCopyableSuppressed
                )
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

    extension Coproduct.Analysis.Case {
        public struct Condition {
            public let expression: ExprSyntax
            public let holds: Bool

            public init(_ expression: ExprSyntax, holds: Bool) {
                self.expression = expression
                self.holds = holds
            }
        }

        public var condition: String? {
            conditions.isEmpty
                ? nil
                : conditions.map {
                    "\($0.holds ? "" : "!")(\($0.expression.trimmedDescription))"
                }.joined(separator: " && ")
        }

        public func conditional(_ source: String) -> String {
            condition.map { "#if \($0)\n\(source)\n#endif" } ?? source
        }

        public func references(_ parameter: TokenSyntax) -> Bool {
            parameters.contains { parameterDeclaration in
                Algebra.Shape.Syntax.Expression.references(
                    in: parameterDeclaration.type,
                    parameters: [parameter.text]
                ).contains(parameter.text)
            }
        }

        public func isDirectReference(to parameter: TokenSyntax) -> Bool {
            guard
                parameters.count == 1,
                let identifier = parameters[0].type.as(IdentifierTypeSyntax.self)
            else { return false }
            return identifier.moduleSelector == nil
                && identifier.genericArgumentClause == nil
                && identifier.name.text == parameter.text
        }

        private static func constructorLabel(
            of parameter: EnumCaseParameterSyntax
        ) -> TokenSyntax? {
            let first = parameter.firstName
            return first?.tokenKind == .wildcard ? nil : first
        }

        public func bindings(_ stem: String = "value") -> [String] {
            parameters.indices.map { "\(stem)\($0)" }
        }

        public func pattern(_ stem: String = "value") -> String {
            parameters.isEmpty
                ? ".\(name.text)" : "let .\(name.text)(\(bindings(stem).joined(separator: ", ")))"
        }

        public func arguments(_ values: [String]) -> String {
            zip(parameters, values).map { parameter, value in
                Self.constructorLabel(of: parameter).map { "\($0.text): \(value)" } ?? value
            }.joined(separator: ", ")
        }

        @available(*, deprecated, renamed: "arguments(_:)")
        public func constructorArguments(_ values: [String]) -> String {
            arguments(values)
        }

        public func expression(_ values: [String]) -> String {
            switch values.count {
            case 0: return "()"
            case 1: return values[0]

            default:
                let elements = zip(parameters, values).map { parameter, value in
                    Self.tupleLabel(of: parameter).map { "\($0.text): \(value)" } ?? value
                }
                return "(\(elements.joined(separator: ", ")))"
            }
        }

        @available(*, deprecated, renamed: "expression(_:)")
        public func payloadExpression(_ values: [String]) -> String {
            expression(values)
        }

        private static func payload(
            of parameters: [EnumCaseParameterSyntax]
        ) -> TypeSyntax {
            switch parameters.count {
            case 0:
                return TypeSyntax(
                    IdentifierTypeSyntax(name: .identifier("Void"))
                )

            case 1:
                return parameters[0].type

            default:
                let elements = parameters.enumerated().map { offset, parameter in
                    let label = tupleLabel(of: parameter)
                    return TupleTypeElementSyntax(
                        firstName: label,
                        colon: label == nil ? nil : .colonToken(trailingTrivia: .space),
                        type: parameter.type,
                        trailingComma: offset == parameters.count - 1
                            ? nil
                            : .commaToken(trailingTrivia: .space)
                    )
                }
                return TypeSyntax(
                    TupleTypeSyntax(elements: TupleTypeElementListSyntax(elements))
                )
            }
        }

        private static func tupleLabel(
            of parameter: EnumCaseParameterSyntax
        ) -> TokenSyntax? {
            if let first = parameter.firstName, first.tokenKind != .wildcard {
                return first
            }
            if let second = parameter.secondName, second.tokenKind != .wildcard {
                return second
            }
            return nil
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
            declaration.inheritanceClause?.inheritedTypes.contains { inherited in
                guard
                    let suppressed = inherited.type.as(SuppressedTypeSyntax.self),
                    let identifier = suppressed.type.as(IdentifierTypeSyntax.self)
                else { return false }
                return identifier.moduleSelector == nil
                    && identifier.genericArgumentClause == nil
                    && identifier.name.text == "Copyable"
            } ?? false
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
            return parameter.name
        }

        private static func access(
            of declaration: EnumDeclSyntax
        ) -> DeclModifierSyntax? {
            for modifier in declaration.modifiers {
                switch modifier.name.tokenKind {
                case .keyword(.public), .keyword(.package), .keyword(.fileprivate):
                    return modifier

                case .keyword(.private):
                    return DeclModifierSyntax(name: .keyword(.fileprivate))

                default:
                    continue
                }
            }
            return nil
        }
    }
#endif
