import SwiftUI

/// The accent spectrum the app is painted with. Android ships several palette
/// styles; this is the same idea here: the obsidian canvas stays Bemo's, while the
/// neon spectrum, the accents and the Daily Mix banner follow the chosen style.
struct BemoPaletteStyle: Identifiable, Hashable {
    let id: String
    let titleKey: String
    let cyan: UInt32
    let indigo: UInt32
    let violet: UInt32
    let magenta: UInt32
    let accent: UInt32
    let accentSoft: UInt32
    let bannerPink: UInt32
    let bannerLavender: UInt32
    let bannerBlue: UInt32

    static let all: [BemoPaletteStyle] = [
        BemoPaletteStyle(
            id: "bemo",
            titleKey: "theme.style.bemo",
            cyan: 0x00C2FF,
            indigo: 0x5E52FF,
            violet: 0x9353FF,
            magenta: 0xEC48D1,
            accent: 0x7F5BFF,
            accentSoft: 0xC4B5FD,
            bannerPink: 0xF5B8EC,
            bannerLavender: 0xC2B7FF,
            bannerBlue: 0xA6E3FF
        ),
        BemoPaletteStyle(
            id: "ocean",
            titleKey: "theme.style.ocean",
            cyan: 0x22D3EE,
            indigo: 0x2563EB,
            violet: 0x3B82F6,
            magenta: 0x06B6D4,
            accent: 0x38BDF8,
            accentSoft: 0xBAE6FD,
            bannerPink: 0xA6E3FF,
            bannerLavender: 0xBFDBFE,
            bannerBlue: 0x67E8F9
        ),
        BemoPaletteStyle(
            id: "sunset",
            titleKey: "theme.style.sunset",
            cyan: 0xFFB86B,
            indigo: 0xFF7A45,
            violet: 0xF2547A,
            magenta: 0xFF4D9E,
            accent: 0xFF8A5B,
            accentSoft: 0xFFD3B8,
            bannerPink: 0xFFC3A8,
            bannerLavender: 0xFFD9C2,
            bannerBlue: 0xFFE7A8
        ),
        BemoPaletteStyle(
            id: "mint",
            titleKey: "theme.style.mint",
            cyan: 0x5EEAD4,
            indigo: 0x22C55E,
            violet: 0x10B981,
            magenta: 0x84CC16,
            accent: 0x34D399,
            accentSoft: 0xBBF7D0,
            bannerPink: 0xD9F99D,
            bannerLavender: 0xA7F3D0,
            bannerBlue: 0x99F6E4
        )
    ]

    static var fallback: BemoPaletteStyle { all[0] }

    static func named(_ id: String) -> BemoPaletteStyle {
        all.first { $0.id == id } ?? fallback
    }
}
