import Testing
@testable import Attnwire

struct SmokeTests {
    @Test func appModuleLoads() { #expect(Bool(true)) }
}
