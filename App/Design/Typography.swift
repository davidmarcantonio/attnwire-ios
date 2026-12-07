import SwiftUI

extension PreferencesValues.ReadingFont {
    var design: Font.Design {
        switch self {
        case .system: .default
        case .serif: .serif
        case .mono: .monospaced
        }
    }
    var label: String {
        switch self {
        case .system: "San Francisco"
        case .serif: "New York"
        case .mono: "Monospaced"
        }
    }
}

extension PreferencesValues.LineSpacing {
    /// Extra points between lines; scaled by Dynamic Type at the call site.
    var points: CGFloat {
        switch self {
        case .tight: 0
        case .standard: 3
        case .relaxed: 7
        }
    }
    var label: String { rawValue.capitalized }
}

extension PreferencesValues.TextWidth {
    var maxWidth: CGFloat? {
        switch self {
        case .readable: 680
        case .wide: 900
        case .full: nil
        }
    }
    var label: String { rawValue.capitalized }
}
