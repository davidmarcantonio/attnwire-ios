import Testing
@testable import Attnwire

@MainActor
struct ReadOnScrollTests {
    let order = ["a", "b", "c", "d", "e", "f"]

    @Test func rowsThatLeaveOverTheTopArePassed() {
        var r = ReadOnScroll()
        #expect(r.passed(order: order, visible: ["a", "b", "c"], scrolling: false) == [])
        #expect(r.passed(order: order, visible: ["b", "c", "d"], scrolling: true) == ["a"])
        // A fling can skip several rows between two reports, or briefly report none.
        #expect(r.passed(order: order, visible: [], scrolling: true) == [])
        #expect(r.passed(order: order, visible: ["e", "f"], scrolling: true) == ["b", "c", "d"])
    }

    @Test func scrollingBackUpPassesNothing() {
        var r = ReadOnScroll()
        _ = r.passed(order: order, visible: ["d", "e", "f"], scrolling: true)
        #expect(r.passed(order: order, visible: ["c", "d", "e"], scrolling: true) == [])
        #expect(r.passed(order: order, visible: ["a", "b", "c"], scrolling: true) == [])
    }

    /// Opening a story or changing tabs takes rows off screen one by one, without scrolling.
    @Test func leavingTheFeedPassesNothing() {
        var r = ReadOnScroll()
        _ = r.passed(order: order, visible: ["a", "b", "c"], scrolling: false)
        #expect(r.passed(order: order, visible: ["b", "c"], scrolling: false) == [])
        #expect(r.passed(order: order, visible: ["c"], scrolling: false) == [])
        #expect(r.passed(order: order, visible: [], scrolling: false) == [])
        #expect(r.passed(order: order, visible: ["a", "b", "c"], scrolling: false) == [])
        #expect(r.passed(order: order, visible: ["b", "c", "d"], scrolling: true) == ["a"])
    }

    @Test func changingTopicStartsOver() {
        var r = ReadOnScroll()
        _ = r.passed(order: order, visible: ["a", "b"], scrolling: false)
        #expect(r.passed(order: ["x", "y"], visible: ["y"], scrolling: true) == [])
    }
}
