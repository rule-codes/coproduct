# coproduct

Use this package when a value is one of several alternatives and you need to take it apart exhaustively: enable the trait Syntax, add the product Coproduct Eliminator, and attach @Eliminator to your own enum to get a nested Eliminator struct, generic over Result, that holds one handler per case and applies the matching one.

Class: atom.

## Products

- `Coproduct` (library)
- `Coproduct Syntax` (library)
- `Coproduct Eliminator` (library)

## Traits

- `Syntax`

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Coproduct_Syntax

- `Coproduct` (enum)
- `Coproduct.Analysis` (struct)
- `Coproduct.Analysis.Case` (struct)
- `Coproduct.Analysis.Case.Condition` (struct)

### Coproduct_Eliminator

- `Eliminator(consuming:asynchronous:throwing:)` (macro)
