import SwiftUI

/// Floating "next" button: jumps to the next timeline/tweet anchor below what's on screen.
struct JumpButton: View {
    let targets: [String]
    let visible: Set<String>
    let proxy: ScrollViewProxy
    /// The target to jump to, worked out at the moment of the press. SwiftUI keeps the action a keyboard shortcut
    /// was first registered with, so `targets` and `visible` in there are from when the button appeared.
    let liveNext: () -> String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Bumped on each tap, so the chevron nudges down in the direction the page moves.
    @State private var taps = 0

    var body: some View {
        // An arrow, not a chevron: down chevrons on this page mean "this section is open".
        Button("Next", systemImage: "arrow.down") { jump() }
            .labelStyle(.iconOnly)
            .font(.title3.weight(.semibold))
            .symbolEffect(.bounce.down, value: taps)
            .symbolEffectsRemoved(reduceMotion)
            .frame(width: 44, height: 44)
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .keyboardShortcut("]", modifiers: [])
            .accessibilityLabel("Next tweet")
            .accessibilityHint("Scrolls to the next item in the timeline or tweets")
            .disabled(next == nil)
    }

    /// Shown only once the Timeline or a tweet is on screen, so it never floats over the summary text,
    /// and only while there's somewhere further down to go, so it never sits there doing nothing. `atEnd` is the bottom
    /// of the page: the last few tweets fit on one screen, so the last one itself rarely becomes the topmost.
    static func shows(visible: Set<String>, in targets: [String], atEnd: Bool = false) -> Bool {
        !atEnd && targets.contains(where: visible.contains) && next(after: visible, in: targets) != nil
    }

    /// The target after the topmost visible one; the first target if none is visible yet.
    var next: String? { Self.next(after: visible, in: targets) }

    static func next(after visible: Set<String>, in targets: [String]) -> String? {
        guard let top = targets.firstIndex(where: visible.contains) else { return targets.first }
        let i = targets.index(after: top)
        return i < targets.endIndex ? targets[i] : nil
    }

    private func jump() {
        guard let next = liveNext() else { return }
        taps += 1
        if reduceMotion { proxy.scrollTo(next, anchor: .top) }
        else { withAnimation(.snappy) { proxy.scrollTo(next, anchor: .top) } }
    }
}
