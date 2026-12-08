import SwiftUI

/// The 7-cell attention meter, taken from the app icon's 7x7 grid. More lit cells = more tweets.
/// Lit cells use the tint (the reader's accent colour); unlit cells are neutral grey.
/// Decorative: callers always show the tweet count as text too, so it is hidden from VoiceOver.
struct AttentionMeter: View {
    enum Axis { case vertical, horizontal }

    let lit: Int
    var axis: Axis = .vertical
    var cellLength: CGFloat = 8
    var cellThickness: CGFloat = 4

    @ScaledMetric(relativeTo: .caption) private var scale: CGFloat = 1
    /// Lit vs unlit must not rely on hue alone: unlit cells become outlines.
    @Environment(\.accessibilityDifferentiateWithoutColor) private var noColorOnly

    static let cells = 7

    init(tweets: Int, axis: Axis = .vertical, cellLength: CGFloat = 8, cellThickness: CGFloat = 4) {
        self.init(lit: Self.level(tweets: tweets), axis: axis, cellLength: cellLength, cellThickness: cellThickness)
    }

    init(lit: Int, axis: Axis = .vertical, cellLength: CGFloat = 8, cellThickness: CGFloat = 4) {
        self.lit = min(max(lit, 0), Self.cells)
        self.axis = axis
        self.cellLength = cellLength
        self.cellThickness = cellThickness
    }

    /// Log scale so a 3-tweet story still shows a cell and a 1,000+ story fills the meter.
    static func level(tweets: Int) -> Int {
        guard tweets > 0 else { return 0 }
        let value = log2(Double(tweets) + 1) * Double(cells) / log2(1400)
        return min(cells, max(1, Int(value.rounded())))
    }

    var body: some View {
        let gap = 2 * scale
        let long = cellLength * scale, short = cellThickness * scale
        Group {
            switch axis {
            case .vertical:
                // Fills from the bottom, like a level meter.
                VStack(spacing: gap) {
                    ForEach((0..<Self.cells).reversed(), id: \.self) { cell($0, width: long, height: short) }
                }
            case .horizontal:
                HStack(spacing: gap) {
                    ForEach(0..<Self.cells, id: \.self) { cell($0, width: long, height: short) }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func cell(_ index: Int, width: CGFloat, height: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: min(width, height) / 3, style: .continuous)
        return Group {
            if index < lit {
                shape.fill(.tint)
            } else if noColorOnly {
                shape.strokeBorder(Color.mutedText, lineWidth: 1)
            } else {
                shape.fill(Color.meterOff)
            }
        }
        .frame(width: width, height: height)
    }
}

#Preview {
    VStack(spacing: 24) {
        HStack(alignment: .bottom, spacing: 16) {
            ForEach([1, 3, 17, 55, 70, 1369], id: \.self) { AttentionMeter(tweets: $0) }
        }
        AttentionMeter(tweets: 17, axis: .horizontal, cellLength: 12, cellThickness: 12)
    }
    .padding()
}
