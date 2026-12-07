import SwiftUI

extension View {
    /// Keeps the reader on the same item when the scroll view's width changes: folding or unfolding an
    /// iPhone Duo, resizing in Split View, or rotating. A point offset is meaningless once text reflows,
    /// so this remembers the top visible item (by id) and scrolls back to it after the width changes.
    ///
    /// `topVisible` returns the item currently at the top. It's sampled only when a user scroll comes to
    /// rest, because visibility reports during a resize describe the half-laid-out new width.
    /// Apply it to the `ScrollView`/`List` itself, inside the `ScrollViewReader` that owns `proxy`.
    func keepsReadingAnchor<ID: Hashable>(_ proxy: ScrollViewProxy, topVisible: @escaping () -> ID?) -> some View {
        modifier(ReadingAnchor(proxy: proxy, topVisible: topVisible))
    }
}

private struct ReadingAnchor<ID: Hashable>: ViewModifier {
    let proxy: ScrollViewProxy
    let topVisible: () -> ID?
    /// Nil until the reader scrolls: at the top there's nothing to restore.
    @State private var pinned: ID?
    @State private var restore: Task<Void, Never>?

    func body(content: Content) -> some View {
        content
            .onScrollPhaseChange { _, phase in
                // Ignore the settle that our own scrollTo causes; the pinned item is already right.
                if phase == .idle, restore == nil { pinned = topVisible() }
            }
            .onGeometryChange(for: CGFloat.self, of: { $0.size.width.rounded() }) { old, new in
                guard old > 0, old != new, let id = pinned else { return }
                restore?.cancel()
                restore = Task { @MainActor in
                    proxy.scrollTo(id, anchor: .top)
                    // Safe-area insets keep changing for a moment after the fold transition, so settle twice.
                    try? await Task.sleep(for: .milliseconds(300))
                    guard !Task.isCancelled else { return }
                    proxy.scrollTo(id, anchor: .top)
                    try? await Task.sleep(for: .milliseconds(300))
                    guard !Task.isCancelled else { return }
                    proxy.scrollTo(id, anchor: .top)
                    restore = nil
                }
            }
    }
}

extension View {
    /// Adds or removes `id` from `set` as this view scrolls on or off screen, for `keepsReadingAnchor`.
    func reportsVisibility(_ id: String, into set: Binding<Set<String>>, threshold: Double = 0.2) -> some View {
        onScrollVisibilityChange(threshold: threshold) { visible in
            if visible { set.wrappedValue.insert(id) } else { set.wrappedValue.remove(id) }
        }
    }
}
