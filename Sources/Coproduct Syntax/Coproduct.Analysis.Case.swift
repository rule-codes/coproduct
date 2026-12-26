#if Syntax
    public import SwiftSyntax
    import Algebra_Shape_Syntax

    extension Coproduct.Analysis {
        public struct Case: Sendable {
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
                name = element.name.withoutTrivia
                parameters =
                    element.parameterClause.map {
                        $0.parameters.map { parameter in
                            parameter.type.hasTrivia
                                ? parameter.with(\.type, parameter.type.trimmed) : parameter
                        }
                    } ?? []
                payload = Self.payload(of: parameters)
            }
        }
    }

    extension Coproduct.Analysis.Case {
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
            return first?.tokenKind == .wildcard ? nil : first.map(label)
        }

        private static func label(_ name: TokenSyntax) -> TokenSyntax {
            let text = Algebra.Shape.Syntax.Member.unescaped(name.text)
            return name.hasTrivia || text != name.text ? .identifier(text) : name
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
                        trailingComma: offset == parameters.indices.last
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
                return label(first)
            }
            if let second = parameter.secondName, second.tokenKind != .wildcard {
                return label(second)
            }
            return nil
        }
    }

    extension Coproduct.Analysis.Case: Swift.Equatable {}
    extension Coproduct.Analysis.Case: Swift.Hashable {}
#endif
