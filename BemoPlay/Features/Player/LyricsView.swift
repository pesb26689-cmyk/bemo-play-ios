import SwiftUI

struct LyricsView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var lyrics: Lyrics = .empty
    @State private var isLoading = true
    @State private var isEditing = false
    @State private var draft = ""

    var body: some View {
        BemoBackground {
            VStack(alignment: .leading, spacing: 12) {
                header
                content
            }
            .padding(18)
        }
        .task { await load() }
        .onChange(of: app.player.currentTrack?.id) { _ in
            Task { await load() }
        }
        .sheet(isPresented: $isEditing) {
            if let track = app.player.currentTrack {
                LyricsEditorSheet(isPresented: $isEditing, draft: draft, track: track)
                    .environmentObject(app)
            }
        }
        .captureForUITest("10-lyrics")
    }

    private var header: some View {
        HStack {
            Text(app.t("lyrics.title"))
                .font(BemoFont.title(20))
                .foregroundStyle(BemoPalette.textPrimary)
            Spacer()
            Button(app.t("lyrics.edit")) {
                draft = lyrics.isSynced ? LRCParser.serialise(lyrics) : lyrics.rawText
                isEditing = true
            }
            .font(BemoFont.label(12))
            .foregroundStyle(BemoPalette.accentSoft)
            .disabled(app.player.currentTrack == nil)
            .accessibilityIdentifier("lyrics.edit")
            CircleIconButton(systemImage: "xmark", accessibility: app.t("common.close")) {
                dismiss()
            }
            .accessibilityIdentifier("lyrics.close")
        }
    }

    @ViewBuilder private var content: some View {
        if isLoading {
            ProgressView().tint(BemoPalette.accentSoft).frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if lyrics.isEmpty {
            EmptyStateCard(
                title: app.t("lyrics.none"),
                message: app.t("lyrics.none.body"),
                systemImage: "quote.bubble",
                primaryTitle: app.t("lyrics.add"),
                primaryAction: {
                    draft = ""
                    isEditing = true
                }
            )
            Spacer()
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if lyrics.isSynced {
                            Text(app.t("lyrics.synced"))
                                .font(BemoFont.caption(11))
                                .foregroundStyle(BemoPalette.accentSoft)
                        }
                        ForEach(Array(lyrics.lines.enumerated()), id: \.element.id) { index, line in
                            Text(line.text)
                                .font(BemoFont.heading(16))
                                .foregroundStyle(isActive(index) ? BemoPalette.textPrimary : BemoPalette.textTertiary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .id(index)
                        }
                    }
                    .padding(.vertical, 8)
                }
                .onChange(of: activeIndex) { index in
                    if let index {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            proxy.scrollTo(index, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    private var activeIndex: Int? {
        lyrics.activeLineIndex(at: app.player.currentTime)
    }

    private func isActive(_ index: Int) -> Bool {
        activeIndex == index
    }

    private func load() async {
        guard let track = app.player.currentTrack else {
            lyrics = .empty
            isLoading = false
            return
        }
        isLoading = true
        let url = app.library.url(for: track)
        lyrics = await app.lyrics.lyrics(for: track, fileURL: url)
        isLoading = false
    }
}

struct LyricsEditorSheet: View {
    @EnvironmentObject private var app: AppModel
    @Binding var isPresented: Bool
    @State var draft: String
    let track: Track

    var body: some View {
        BemoBackground {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(app.t("lyrics.edit"))
                        .font(BemoFont.title(18))
                        .foregroundStyle(BemoPalette.textPrimary)
                    Spacer()
                    Button(app.t("common.cancel")) { isPresented = false }
                        .foregroundStyle(BemoPalette.textSecondary)
                    Button(app.t("lyrics.save")) {
                        try? app.lyrics.save(text: draft, for: track)
                        app.showToast(app.t("lyrics.saved"))
                        isPresented = false
                    }
                    .foregroundStyle(BemoPalette.accentSoft)
                }
                Text(app.t("lyrics.hint"))
                    .font(BemoFont.caption(11))
                    .foregroundStyle(BemoPalette.textTertiary)
                TextEditor(text: $draft)
                    .font(BemoFont.body(14))
                    .scrollContentBackground(.hidden)
                    .background(BemoPalette.card)
                    .foregroundStyle(BemoPalette.textPrimary)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .padding(18)
        }
    }
}

struct EqualizerView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        BemoBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text(app.t("eq.title"))
                            .font(BemoFont.title(20))
                            .foregroundStyle(BemoPalette.textPrimary)
                        Spacer()
                        CircleIconButton(systemImage: "xmark", accessibility: app.t("common.close")) {
                            dismiss()
                        }
                    }

                    Toggle(isOn: $app.settings.equalizerEnabled) {
                        Text(app.t("eq.enabled"))
                            .font(BemoFont.label(13))
                            .foregroundStyle(BemoPalette.textPrimary)
                    }
                    .tint(BemoPalette.neonViolet)

                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(EqualizerPreset.allCases) { preset in
                                BemoChip(title: app.t(preset.titleKey), selected: app.settings.equalizerPreset == preset.rawValue) {
                                    app.settings.applyPreset(preset)
                                }
                            }
                        }
                    }
                    .scrollIndicators(.hidden)

                    VStack(spacing: 14) {
                        ForEach(Array(SettingsStore.equalizerFrequencies.enumerated()), id: \.offset) { index, frequency in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(bandLabel(frequency))
                                        .font(BemoFont.caption(11))
                                        .foregroundStyle(BemoPalette.textSecondary)
                                    Spacer()
                                    Text(String(format: "%+.1f dB", gain(index)))
                                        .font(BemoFont.mono(11))
                                        .foregroundStyle(BemoPalette.textPrimary)
                                }
                                Slider(value: gainBinding(index), in: -12...12, step: 0.5)
                                    .tint(BemoPalette.neonViolet)
                                    .accessibilityIdentifier("eq.band.\(index)")
                            }
                        }
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(BemoPalette.card)
                            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
                    )
                    .disabled(!app.settings.equalizerEnabled)
                }
                .padding(18)
            }
            .scrollIndicators(.hidden)
        }
        .captureForUITest("11-equalizer")
    }

    private func bandLabel(_ frequency: Float) -> String {
        if frequency >= 1000 {
            return String(format: "%.0f kHz", frequency / 1000)
        }
        return String(format: "%.0f Hz", frequency)
    }

    private func gain(_ index: Int) -> Double {
        app.settings.equalizerGains.indices.contains(index) ? app.settings.equalizerGains[index] : 0
    }

    private func gainBinding(_ index: Int) -> Binding<Double> {
        Binding(
            get: { gain(index) },
            set: { newValue in
                var gains = SettingsStore.normalizedGains(app.settings.equalizerGains)
                while gains.count <= index { gains.append(0) }
                gains[index] = newValue
                app.settings.equalizerGains = gains
                app.settings.equalizerPreset = "custom"
            }
        )
    }
}
