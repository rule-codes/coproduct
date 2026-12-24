# coproduct

Use this package when a value is one of several alternatives and you need to take it apart exhaustively: with the trait Syntax, @Eliminator of Coproduct Eliminator gives your enum one handler per case. The product Coproduct is empty on released compilers: it needs variadic enums.

Class: atom.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/coproduct", branch: "main")`
- `.product(name: "Coproduct", package: "coproduct")`
- `.product(name: "Coproduct Syntax", package: "coproduct")`, which needs `traits: ["Syntax"]` on the `.package` line
- `.product(name: "Coproduct Eliminator", package: "coproduct")`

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

### Coproduct_Eliminator

- `Eliminator(consuming:asynchronous:throwing:)` (macro)

### Coproduct_Syntax

- `Coproduct` (enum)
- `Coproduct.Analysis` (struct)
- `Coproduct.Analysis.Case` (struct)
- `Coproduct.Analysis.Case.Condition` (struct)
