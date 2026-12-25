/// Finds the feed rows a reader has scrolled past: the ones that left over the top of the list while it was scrolling.
/// Rows also leave the screen when a story opens, the tab changes, or the reader scrolls back up. Those aren't read.
struct ReadOnScroll {
    /// The top row on screen at the last change.
    private var top: String?

    /// Slugs passed since the last call. `order` is the whole list, top to bottom; `visible` is what's on screen now.
    mutating func passed(order: [String], visible: Set<String>, scrolling: Bool) -> [String] {
        guard let new = order.firstIndex(where: visible.contains) else { return [] }
        let old = top.flatMap(order.firstIndex(of:))
        top = order[new]
        guard scrolling, let old, old < new else { return [] }
        return Array(order[old..<new])
    }
}
