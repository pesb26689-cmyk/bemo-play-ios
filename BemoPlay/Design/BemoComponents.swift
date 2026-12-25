import SwiftUI

/// Elevated glass card with a translucent rim and an optional ambient neon glow.
struct BemoGlowCard<Content: View>: View {
    var glow: Color = BemoPalette.glow
    var padding: CGFloat = 18
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: BemoRadius.card, style: .continuous)
                    .fill(BemoPalette.card.opacity(0.92))
                    .overlay(
                        RoundedRectangle(cornerRadius: BemoRadius.card, style: .continuous)
                            .strokeBorder(BemoGradient.glassBorder, lineWidth: 1)
                    )
                    .shadow(color: glow.opacity(0.22), radius: 22, x: 0, y: 10)
            )
    }
}

struct GradientPillButton: View {
    let title: String
    var systemImage: String? = nil
    var compact: Bool = false
    var enabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage).font(.system(size: compact ? 13 : 15, weight: .bold))
                }
                Text(title)
                    .font(BemoFont.label(compact ? 13 : 15))
                    .lineLimit(1)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? 16 : 22)
            .padding(.vertical, compact ? 9 : 13)
            .background(
                Capsule(style: .continuous)
                    .fill(BemoGradient.accentButton)
                    .opacity(enabled ? 1 : 0.4)
                    .shadow(color: BemoPalette.neonMagenta.opacity(enabled ? 0.35 : 0), radius: 14, y: 6)
            )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct CircleIconButton: View {
    let systemImage: String
    var selected: Bool = false
    var size: CGFloat = 38
    var accessibility: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(selected ? BemoPalette.selectedChipText : BemoPalette.textPrimary)
                .frame(width: size, height: size)
                .background(
                    Circle()
                        .fill(selected ? AnyShapeStyle(BemoPalette.selectedChipFill) : AnyShapeStyle(BemoPalette.cardElevated))
                        .overlay(Circle().strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibility ?? systemImage)
    }
}

struct BemoChip: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(BemoFont.label(13))
                .foregroundStyle(selected ? BemoPalette.selectedChipText : BemoPalette.textSecondary)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    Capsule(style: .continuous)
                        .fill(selected ? AnyShapeStyle(BemoPalette.selectedChipFill) : AnyShapeStyle(BemoPalette.cardElevated.opacity(0.85)))
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(selected ? Color.clear : BemoPalette.cardBorder, lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
    }
}

struct SectionHeader: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack {
            Text(title)
                .font(BemoFont.heading(16))
                .foregroundStyle(BemoPalette.textPrimary)
            Spacer()
            if let action, let actionTitle {
                Button(actionTitle, action: action)
                    .font(BemoFont.label(12))
                    .foregroundStyle(BemoPalette.accentSoft)
            }
        }
    }
}

/// Artwork thumbnail: real embedded artwork, or a deterministic gradient placeholder
/// derived from the album name so a library without covers still looks like Bemo Play.
struct ArtworkView: View {
    var data: Data?
    var seed: String
    var corner: CGFloat = 12
    var symbol: String = "music.note"

    private var placeholderColors: [Color] {
        let palettes: [[Color]] = [
            [BemoPalette.neonIndigo, BemoPalette.neonMagenta],
            [BemoPalette.neonCyan, BemoPalette.neonIndigo],
            [BemoPalette.neonViolet, BemoPalette.neonCyan],
            [BemoPalette.neonMagenta, BemoPalette.accentSoft],
            [BemoPalette.neonIndigo, BemoPalette.neonViolet]
        ]
        var hash = 5381
        for byte in seed.utf8 { hash = ((hash << 5) &+ hash) &+ Int(byte) }
        let index = abs(hash) % palettes.count
        return palettes[index]
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let data, let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    LinearGradient(colors: placeholderColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: symbol)
                        .font(.system(size: min(geo.size.width, geo.size.height) * 0.34, weight: .bold))
                        .foregroundStyle(.white.opacity(0.85))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        }
    }
}

struct EmptyStateCard: View {
    let title: String
    let message: String
    var systemImage: String = "music.note.list"
    var primaryTitle: String? = nil
    var primaryAction: (() -> Void)? = nil

    var body: some View {
        BemoGlowCard(padding: 24) {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: systemImage)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(BemoPalette.accentSoft)
                    .frame(width: 64, height: 64)
                    .background(Circle().fill(BemoPalette.cardElevated))
                Text(title)
                    .font(BemoFont.title(19))
                    .foregroundStyle(BemoPalette.textPrimary)
                Text(message)
                    .font(BemoFont.body(14))
                    .foregroundStyle(BemoPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let primaryTitle, let primaryAction {
                    GradientPillButton(title: primaryTitle, systemImage: "plus", compact: true, action: primaryAction)
                        .padding(.top, 4)
                }
            }
        }
    }
}

/// Small rounded "chip" used for technical track facts (sample rate, bitrate, format).
struct FactChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(BemoFont.mono(11))
            .foregroundStyle(BemoPalette.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(
                Capsule().fill(BemoPalette.cardElevated.opacity(0.9))
                    .overlay(Capsule().strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
            )
    }
}
