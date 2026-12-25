import SwiftUI

/// Bemo Play design tokens, ported one to one from the Android app's
/// `BemoPalette` / `BemoShapes` so both platforms carry the same identity.
enum BemoPalette {
    /// The style in use. A reference box rather than a mutable static, so the whole
    /// app can read it from anywhere without concurrency surprises.
    final class ThemeBox {
        var style: BemoPaletteStyle = BemoPaletteStyle.fallback
    }

    static let theme = ThemeBox()

    static func apply(_ style: BemoPaletteStyle) {
        theme.style = style
    }

    // Obsidian velvet canvas
    static let backgroundTop = Color(hex: 0x131029)
    static let background = Color(hex: 0x07070F)
    static let backgroundBottom = Color(hex: 0x040408)

    // Translucent glass surfaces
    static let card = Color(hex: 0x111120)
    static let cardElevated = Color(hex: 0x191830)
    static let cardGlass = Color(hex: 0x121224, alpha: 0.86)
    static let cardBorder = Color.white.opacity(0.13)
    static let cardBorderStrong = Color(hex: 0x8F6BFF, alpha: 0.28)

    // Bemo Play logo neon spectrum, following the selected palette style
    static var neonCyan: Color { Color(hex: theme.style.cyan) }
    static var neonIndigo: Color { Color(hex: theme.style.indigo) }
    static var neonViolet: Color { Color(hex: theme.style.violet) }
    static var neonMagenta: Color { Color(hex: theme.style.magenta) }

    // Accents
    static var glow: Color { neonViolet }
    static var accent: Color { Color(hex: theme.style.accent) }
    static var accentSoft: Color { Color(hex: theme.style.accentSoft) }

    // Typography
    static let textPrimary = Color(hex: 0xF6F5FC)
    static let textSecondary = Color(hex: 0xA4A0C2)
    static let textTertiary = Color(hex: 0x6E6A8F)

    // Outlines and active pills
    static let outline = Color(hex: 0x2E2A4A)
    static let selectedChipFill = Color(hex: 0xF2EEFF)
    static let selectedChipText = Color(hex: 0x0E0922)

    // Daily Mix luminous silk banner
    static var bannerPink: Color { Color(hex: theme.style.bannerPink) }
    static var bannerLavender: Color { Color(hex: theme.style.bannerLavender) }
    static var bannerBlue: Color { Color(hex: theme.style.bannerBlue) }
    static let bannerText = Color(hex: 0x140D2B)

    static let danger = Color(hex: 0xFF6B8A)
}

enum BemoRadius {
    static let card: CGFloat = 28
    static let banner: CGFloat = 26
    static let artwork: CGFloat = 22
    static let smallCard: CGFloat = 20
    static let navBar: CGFloat = 32
}

enum BemoGradient {
    /// Full-spectrum brand gradient matching the 3D logo.
    static var brand: LinearGradient {
        LinearGradient(
            colors: [BemoPalette.neonCyan, BemoPalette.neonIndigo, BemoPalette.neonViolet, BemoPalette.neonMagenta],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// Vibrant CTA gradient for primary pill actions and Shuffle buttons.
    static var accentButton: LinearGradient {
        LinearGradient(
            colors: [BemoPalette.neonIndigo, BemoPalette.neonViolet, BemoPalette.neonMagenta],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    /// Daily Mix silk banner.
    static var banner: LinearGradient {
        LinearGradient(
            colors: [BemoPalette.bannerPink, BemoPalette.bannerLavender, BemoPalette.bannerBlue],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    /// Canvas gradient.
    static var canvas: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: BemoPalette.backgroundTop, location: 0.0),
                .init(color: BemoPalette.background, location: 0.38),
                .init(color: BemoPalette.backgroundBottom, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    /// Luminous hairline used on obsidian glass cards.
    static var glassBorder: LinearGradient {
        LinearGradient(
            colors: [
                Color.white.opacity(0.18),
                BemoPalette.neonViolet.opacity(0.24),
                BemoPalette.neonCyan.opacity(0.16),
                Color.white.opacity(0.05)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

enum BemoFont {
    static func title(_ size: CGFloat = 20) -> Font { .system(size: size, weight: .bold, design: .rounded) }
    static func heading(_ size: CGFloat = 17) -> Font { .system(size: size, weight: .semibold, design: .rounded) }
    static func body(_ size: CGFloat = 15) -> Font { .system(size: size, weight: .regular, design: .rounded) }
    static func label(_ size: CGFloat = 13) -> Font { .system(size: size, weight: .semibold, design: .rounded) }
    static func caption(_ size: CGFloat = 12) -> Font { .system(size: size, weight: .medium, design: .rounded) }
    static func mono(_ size: CGFloat = 12) -> Font { .system(size: size, weight: .medium, design: .monospaced) }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}
