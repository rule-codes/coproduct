#if Syntax
    import SwiftSyntax

    extension SyntaxProtocol {
        var hasTrivia: Bool {
            leadingTriviaLength != .zero || trailingTriviaLength != .zero
        }

        var withoutTrivia: Self {
            hasTrivia ? trimmed : self
        }
    }
#endif
