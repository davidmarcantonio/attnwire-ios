import SwiftUI
import UIKit

extension PreferencesValues.Accent {
    var color: Color { Color(uiColor: uiColor) }

    // Light values are dark enough for 4.5:1 text on white; dark values for 4.5:1 on black.
    // Brand colours live in the asset catalog (BrandGreen / BrandPurple), same contrast rules.
    var uiColor: UIColor {
        switch self {
        case .wireGreen: UIColor(resource: .brandGreen)
        case .attnPurple: UIColor(resource: .brandPurple)
        case .signalYellow: .adaptive(light: (0.60, 0.40, 0.00), dark: (0.98, 0.76, 0.10))
        case .ocean: .adaptive(light: (0.04, 0.37, 0.68), dark: (0.40, 0.70, 1.00))
        case .mint: .adaptive(light: (0.00, 0.45, 0.37), dark: (0.30, 0.85, 0.72))
        case .coral: .adaptive(light: (0.75, 0.22, 0.18), dark: (1.00, 0.55, 0.48))
        case .graphite: .adaptive(light: (0.33, 0.33, 0.35), dark: (0.78, 0.78, 0.80))
        }
    }

    /// The colour dot for menus. Menu rows re-tint template images with the app's tint and ignore
    /// foregroundStyle, so the dot is a pre-coloured image that always renders in its own colour.
    var swatch: Image {
        let dot = UIImage(systemName: "circle.fill") ?? UIImage()
        return Image(uiImage: dot.withTintColor(uiColor, renderingMode: .alwaysOriginal))
    }

    var label: String {
        switch self {
        case .wireGreen: "Wire Green"
        case .attnPurple: "Attention Purple"
        case .signalYellow: "Signal Yellow"
        case .ocean: "Ocean"
        case .mint: "Mint"
        case .coral: "Coral"
        case .graphite: "Graphite"
        }
    }
}

extension PreferencesValues.Theme {
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light, .sepia: .light
        case .dark: .dark
        }
    }
    /// Sepia overrides backgrounds; other themes use system backgrounds (which handle Increase Contrast).
    var background: Color? {
        self == .sepia ? Color(red: 0.96, green: 0.93, blue: 0.85) : nil
    }
    var label: String { rawValue.capitalized }
}

private struct ThemedBackground: ViewModifier {
    @Environment(Preferences.self) private var prefs
    func body(content: Content) -> some View {
        if let bg = prefs.values.theme.background {
            content.scrollContentBackground(.hidden).background(bg)
        } else {
            content
        }
    }
}

extension View {
    /// Applies the sepia background to lists/scroll views when selected.
    func themedBackground() -> some View { modifier(ThemedBackground()) }
}

extension Color {
    /// Muted text that stays well above 4.5:1 on every theme background, unlike `.secondary`/.tertiary on iOS 27.
    /// About 8:1 on white and 9:1 on black, so small thin digits (the iPad audit sampled "5" and "7") still pass.
    static let mutedText = adaptive(light: (0.31, 0.31, 0.34), dark: (0.74, 0.74, 0.77))

    /// Unlit attention-meter cell: a neutral grey, so lit cells (drawn in the accent) stay at least 3:1 against it
    /// for every accent in light and dark. `DesignTests` checks this.
    static let meterOff = Color(uiColor: .meterOff)
    /// Topic names in meta lines. BrandPurple is about 6:1 on white and 8:1 on black.
    static let topic = Color(.brandPurple)

    /// A color that switches between light- and dark-mode sRGB values.
    static func adaptive(light: (CGFloat, CGFloat, CGFloat), dark: (CGFloat, CGFloat, CGFloat)) -> Color {
        Color(uiColor: UIColor.adaptive(light: light, dark: dark))
    }
}

extension UIColor {
    /// See `Color.meterOff`.
    static let meterOff = adaptive(light: (0.88, 0.88, 0.90), dark: (0.22, 0.22, 0.24))

    /// A color that switches between light- and dark-mode sRGB values.
    static func adaptive(light: (CGFloat, CGFloat, CGFloat), dark: (CGFloat, CGFloat, CGFloat)) -> UIColor {
        UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: 1)
        }
    }
}
