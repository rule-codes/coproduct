#if os(macOS) && Syntax
    import Compiler_Test_Support
    import Foundation
    import Testing

    @Suite
    private struct `Compiler Tests` {
        @Test
        func `eliminator construction requires every case`() throws {
            let products = try Compiler.Products(holding: "Coproduct Eliminator", above: Bundle.module)
            let fixture = try #require(Bundle.module.resourceURL)
                .appendingPathComponent("Fixtures")
                .appendingPathComponent("Incomplete Eliminator.swift")
            let run = try Compiler.run(
                [
                    "-enable-upcoming-feature", "MemberImportVisibility",
                    "-warnings-as-errors",
                    "-typecheck",
                    "-swift-version", "6",
                    "-enable-experimental-feature", "Lifetimes",
                    "-module-name", "Proof",
                ] + products.search + products.plugins(["Eliminator Macro Plugin"]) + [fixture.path]
            )

            #expect(run.rejected, "Fixture unexpectedly typechecked")
            #expect(run.resolved, "\(run.output)")
            #expect(run.output.contains("missing argument for parameter 'second' in call"))
        }
    }
#endif
