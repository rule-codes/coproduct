#if Syntax
    import Coproduct_Eliminator
    import Standard_Library_Extensions_Test_Support
    import Testing

    @Eliminator
    private enum Signal {
        case quiet
        case one(Int)
        case unnamed(_ code: Int, _ note: String)
        case mixed(Int, note: String)
    }

    private struct Token: ~Copyable {
        let value: Int

        consuming func spend() -> Int { value }
    }

    @Eliminator(consuming: true)
    private enum Owned: ~Copyable {
        case token(Token)
        case none
    }

    @Eliminator(consuming: true, asynchronous: true, throwing: true)
    private enum Every {
        case value(Int)
    }

    @Eliminator
    private enum Legacy {
        case found(Int!)
    }

    private struct Outcome: ~Copyable {}

    private func discard(_: consuming Outcome) {}

    private final class Log {
        var handlers: [String] = []
    }

    @Test
    func `a handler's tuple takes a parameter's second name when it has no first name`() {
        let eliminator = Signal.Eliminator<String>(
            quiet: { "quiet" },
            one: { "\($0)" },
            unnamed: { "\($0.code):\($0.note)" },
            mixed: { "\($0.0):\($0.note)" }
        )

        #expect(eliminator(.unnamed(1, "a")) == "1:a")
        #expect(eliminator(.mixed(2, note: "b")) == "2:b")
    }

    @Test
    func `calling the eliminator runs only the handler of the value's case and returns its result`() {
        let log = Log()
        let eliminator = Signal.Eliminator<String>(
            quiet: {
                log.handlers.append("quiet")
                return "quiet"
            },
            one: {
                log.handlers.append("one")
                return "\($0)"
            },
            unnamed: {
                log.handlers.append("unnamed")
                return $0.note
            },
            mixed: {
                log.handlers.append("mixed")
                return $0.note
            }
        )

        #expect(eliminator(.one(7)) == "7")
        #expect(eliminator(.quiet) == "quiet")
        #expect(log.handlers == ["one", "quiet"])
    }

    @Test
    func `a consuming eliminator passes a noncopyable payload on consuming`() {
        let eliminator = Owned.Eliminator<Int>(
            token: { $0.spend() },
            none: { 0 }
        )

        #expect(eliminator(.token(Token(value: 7))) == 7)
        #expect(eliminator(.none) == 0)
    }

    @Test
    func `an implicitly unwrapped payload reaches its handler as an optional`() {
        let eliminator = Legacy.Eliminator<Int>(found: { $0 ?? 0 })

        #expect(eliminator(.found(7)) == 7)
        #expect(eliminator(.found(nil)) == 0)
    }

    @Test(.hang)
    func `the result may be noncopyable with every option`() async throws {
        let eliminator = Every.Eliminator<Outcome>(value: { _ in Outcome() })
        let outcome = try await eliminator(.value(1))

        discard(outcome)
    }
#endif
