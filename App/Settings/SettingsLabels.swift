import Foundation

extension PreferencesValues.Density { var label: String { self == .compact ? "Compact" : "Comfortable" } }
extension PreferencesValues.MarkRead { var label: String { self == .onOpen ? "When Opened" : "When Scrolled Past" } }
extension PreferencesValues.OpenLinksIn { var label: String { self == .inApp ? "In App" : "Safari" } }
extension PreferencesValues.SwipeAction {
    var label: String {
        switch self {
        case .save: "Save"
        case .markRead: "Mark as Read"
        case .share: "Share"
        case .none: "None"
        }
    }
}
extension PreferencesValues.AppIcon {
    var label: String {
        switch self {
        case .default: "Attention"
        case .mono: "Paper"
        case .night: "Night"
        }
    }
    /// Asset-catalog name passed to `setAlternateIconName`; nil is the primary icon.
    var alternateName: String? {
        switch self {
        case .default: nil
        case .mono: "AppIcon-Mono"
        case .night: "AppIcon-Night"
        }
    }
    /// Preview image in the asset catalog, rendered from the icon by docs/brand/icon/gen-layers.py
    /// (alternate icons can't be loaded as images at runtime).
    var previewName: String { "IconPreview-\(alternateName ?? "AppIcon")" }
}
