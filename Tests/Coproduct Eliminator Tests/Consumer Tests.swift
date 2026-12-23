#if Syntax
    import Coproduct_Eliminator
    import Testing

    @Eliminator
    private enum Selection {
        case none
        case name(String)
        case pair(Int, String)
    }

    @Eliminator
    private enum LabeledSelection {
        case labeled(code: Int, note: String)
    }

    private struct LinearToken: ~Copyable {
        let value: Int
    }

    @Eliminator
    private enum LinearSelection: ~Copyable {
        case pair(LinearToken, LinearToken)
    }

    private struct LinearOutcome: ~Copyable {}
    private struct ScopedOutcome: ~Escapable {}

    private func consume(_: consuming LinearOutcome) {}
    private func consume(_: consuming ScopedOutcome) {}

    @Test
    func `derived product exhaustively eliminates every case shape`() {
        let eliminator = Selection.Eliminator<String>(
            none: { "none" },
            name: { $0 },
            pair: { "\($0.0):\($0.1)" }
        )

        #expect(eliminator(.pair(42, "Blob")) == "42:Blob")
    }

    @Test
    func `derived product may eliminate into a noncopyable carrier`() {
        let eliminator = Selection.Eliminator<LinearOutcome>(
            none: { LinearOutcome() },
            name: { _ in LinearOutcome() },
            pair: { _ in LinearOutcome() }
        )
        let selection = Selection.pair(42, "Blob")
        let outcome = eliminator(selection)

        consume(outcome)
    }

    @Test
    func `derived product may eliminate into a nonescapable carrier`() {
        let eliminator = Selection.Eliminator<ScopedOutcome>(
            none: { ScopedOutcome() },
            name: { _ in ScopedOutcome() },
            pair: { _ in ScopedOutcome() }
        )
        let selection = Selection.pair(42, "Blob")
        let outcome = eliminator(selection)

        consume(outcome)
    }

    @Test
    func `derived eliminator preserves labeled payload structure`() {
        let eliminator = LabeledSelection.Eliminator<String>(
            labeled: { "\($0.code):\($0.note)" }
        )

        #expect(eliminator(.labeled(code: 42, note: "Blob")) == "42:Blob")
    }

    @Test
    func `derived eliminator borrows a noncopyable tuple payload`() {
        let eliminator = LinearSelection.Eliminator<Int>(
            pair: { _, _ in 42 }
        )
        let selection = LinearSelection.pair(
            LinearToken(value: 20),
            LinearToken(value: 22)
        )

        #expect(eliminator(selection) == 42)
    }

    @Eliminator
    private enum Empty {}

    @Test
    func `empty coproduct has a unique empty product of handlers`() {
        _ = Empty.Eliminator<Int>()
        _ = Empty.Eliminator<LinearOutcome>()
    }

    @Eliminator
    private enum Outcomes {
        case done(Result<Int, any Swift.Error>)
    }

    private enum Named {
        @Eliminator
        fileprivate enum Result {
            case value(Int)
        }
    }

    @Eliminator
    private enum Parameterised<Result> {
        case value(Result)
    }

    @Eliminator
    private indirect enum Chain {
        case end
        case link(Self)
        case branch([Self], Self?)
    }

    @Eliminator
    private enum Composed: ~Copyable & ~Escapable {
        case value(Int)
    }

    @Eliminator
    private enum Qualified: ~Swift.Copyable {
        case value(Int)
    }

    @Eliminator
    private enum Generic<Element: ~Copyable>: ~Copyable {
        case pair(Element, Element)
    }

    @Eliminator
    private enum Keywords {
        case labels(`let`: Int, `var`: Int)
        case single(`let`: Int)
    }

    @Test
    func `the result parameter takes a name that the enum does not use`() {
        let standard = Outcomes.Eliminator<Int>(done: { _ in 1 })
        let owner = Named.Result.Eliminator<Int>(value: { $0 })
        let parameter = Parameterised<String>.Eliminator<Int>(value: { $0.count })

        #expect(standard(.done(.success(0))) == 1)
        #expect(owner(.value(2)) == 2)
        #expect(parameter(.value("abc")) == 3)
    }

    @Test
    func `Self in a payload means the enum`() {
        let eliminator = Chain.Eliminator<Int>(end: { 0 }, link: { _ in 1 }, branch: { $0.0.count })

        #expect(eliminator(.link(.end)) == 1)
        #expect(eliminator(.branch([.end, .end], nil)) == 2)
    }

    @Test
    func `a suppression written in a composition or with its module borrows the value`() {
        let composed = Composed.Eliminator<Int>(value: { $0 })
        let qualified = Qualified.Eliminator<Int>(value: { $0 })

        #expect(composed(.value(1)) == 1)
        #expect(qualified(.value(2)) == 2)
    }

    @Test
    func `a noncopyable enum hands each value of a case to its handler on its own`() {
        let eliminator = Generic<Int>.Eliminator<Int>(pair: { first, second in (copy first) + (copy second) })

        #expect(eliminator(.pair(1, 2)) == 3)
    }

    @Test
    func `a keyword label needs no escaping in the expansion`() {
        let eliminator = Keywords.Eliminator<Int>(labels: { $0.let + $0.var }, single: { $0 })

        #expect(eliminator(.labels(let: 1, var: 2)) == 3)
    }
#endif
