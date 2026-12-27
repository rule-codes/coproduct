#if Syntax
    import SwiftSyntax
    import SwiftSyntaxMacros
    import Algebra_Shape_Syntax

    struct Macro: MemberMacro {}

    extension Macro {
        static func expansion(
            of node: AttributeSyntax,
            providingMembersOf declaration: some DeclGroupSyntax,
            conformingTo _: [TypeSyntax],
            in context: some MacroExpansionContext
        ) throws(Algebra.Shape.Failure) -> [DeclSyntax] {
            guard let declaration = declaration.as(EnumDeclSyntax.self) else {
                throw Algebra.Shape.Failure("@Eliminator applies to an enum declaration only.")
            }
            let arguments = node.arguments?.as(LabeledExprListSyntax.self) ?? []
            func enabled(_ label: String) throws(Algebra.Shape.Failure) -> Bool {
                guard let expression = arguments.first(where: { $0.label?.text == label })?.expression
                else { return false }
                guard let literal = expression.as(BooleanLiteralExprSyntax.self) else {
                    throw Algebra.Shape.Failure(
                        "@Eliminator requires literal Boolean effect and ownership choices"
                    )
                }
                return literal.literal.text == "true"
            }
            return Eliminator.Derivation.expansion(
                of: declaration,
                lexicalContext: context.lexicalContext,
                consuming: try enabled("consuming"),
                asynchronous: try enabled("asynchronous"),
                throwing: try enabled("throwing")
            )
        }
    }
#endif
