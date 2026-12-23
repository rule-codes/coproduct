#if Syntax
    public import SwiftSyntax

    extension Coproduct.Analysis.Case {
        public struct Condition: Sendable {
            public let expression: ExprSyntax
            public let holds: Bool

            public init(_ expression: ExprSyntax, holds: Bool) {
                self.expression = expression
                self.holds = holds
            }
        }
    }
#endif
