import SwiftUI

struct PlayerView: View {
    @EnvironmentObject private var app: AppModel
    @State private var isScrubbing = false
    @State private var scrubValue: Double = 0
    @State private var glowColor: Color = BemoPalette.neonViolet

    private var player: PlaybackEngine { app.player }

    var body: some View {
        VStack(spacing: 18) {
            header
            artwork
            titleBlock
            progressBlock
            transport
            secondaryControls
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(backdrop)
        .sheet(isPresented: $app.showLyrics) {
            LyricsView()
                .environmentObject(app)
        }
        .sheet(isPresented: $app.showQueue) {
            QueueView()
                .environmentObject(app)
        }
        .sheet(isPresented: $app.showEqualizer) {
            EqualizerView()
                .environmentObject(app)
        }
        .sheet(isPresented: $app.showSleepTimer) {
            SleepTimerView()
                .environmentObject(app)
        }
        .sheet(isPresented: $app.showBookmarks) {
            BookmarksView()
                .environmentObject(app)
        }
        .sheet(item: $app.editingTrack) { track in
            EditSongSheet(track: track)
                .environmentObject(app)
        }
        .captureForUITest("02-player")
        .onAppear { updateGlow() }
        .onChange(of: player.currentTrack?.id) { _ in updateGlow() }
    }

    /// The decorative canvas lives in the background so its fixed size can never
    /// widen the layout (a ZStack would size itself to the largest child).
    private var backdrop: some View {
        ZStack {
            BemoGradient.canvas
            Circle()
                .fill(
                    RadialGradient(
                        colors: [glowColor.opacity(0.35), .clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 420
                    )
                )
                .frame(width: 620, height: 620)
                .offset(y: -200)
        }
        .ignoresSafeArea()
    }

    private func updateGlow() {
        guard let track = player.currentTrack,
              let data = app.library.artworkData(for: track),
              let rgb = ColorPalette.dominantColor(from: data) else {
            glowColor = BemoPalette.neonViolet
            return
        }
        glowColor = Color(.sRGB, red: rgb.red, green: rgb.green, blue: rgb.blue, opacity: 1)
    }

    private var header: some View {
        HStack {
            CircleIconButton(systemImage: "chevron.down", accessibility: app.t("common.close")) {
                app.showNowPlaying = false
            }
            .accessibilityIdentifier("player.close")
            Spacer()
            Text(app.t("player.now_playing"))
                .font(BemoFont.label(13))
                .foregroundStyle(BemoPalette.textSecondary)
            Spacer()
            Menu {
                Button {
                    app.showQueue = true
                } label: { Label(app.t("player.queue"), systemImage: "list.bullet") }
                Button {
                    app.showSleepTimer = true
                } label: { Label(app.t("player.sleep_timer"), systemImage: "moon.zzz") }
                Button {
                    app.showEqualizer = true
                } label: { Label(app.t("player.equalizer"), systemImage: "slider.vertical.3") }
                Button {
                    app.showLyrics = true
                } label: { Label(app.t("lyrics.title"), systemImage: "quote.bubble") }
                Button {
                    app.showBookmarks = true
                } label: { Label(app.t("bookmarks.title"), systemImage: "bookmark") }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(BemoPalette.textPrimary)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(BemoPalette.cardElevated))
            }
            .accessibilityIdentifier("player.menu")
        }
    }

    private var artwork: some View {
        Group {
            if let track = player.currentTrack {
                ArtworkView(data: app.library.artworkData(for: track), seed: track.displayAlbum, corner: BemoRadius.artwork)
                    .aspectRatio(1, contentMode: .fit)
                    .shadow(color: glowColor.opacity(0.45), radius: 30, y: 16)
            } else {
                RoundedRectangle(cornerRadius: BemoRadius.artwork, style: .continuous)
                    .fill(BemoPalette.card)
                    .aspectRatio(1, contentMode: .fit)
                    .overlay(
                        Image(systemName: "music.note")
                            .font(.system(size: 54, weight: .semibold))
                            .foregroundStyle(BemoPalette.textTertiary)
                    )
            }
        }
        .padding(.horizontal, 6)
    }

    private var titleBlock: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(player.currentTrack?.title ?? app.t("player.no_track"))
                    .font(BemoFont.title(23))
                    .foregroundStyle(BemoPalette.textPrimary)
                    .lineLimit(1)
                    .accessibilityIdentifier("player.title")
                Text(player.currentTrack?.displayArtist ?? app.t("player.no_track.body"))
                    .font(BemoFont.body(13))
                    .foregroundStyle(BemoPalette.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
            Button {
                if let track = player.currentTrack { app.beginEditing(track) }
            } label: {
                Image(systemName: "pencil")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(BemoPalette.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(BemoPalette.cardElevated))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("player.editInfo")

            Button {
                app.showLyrics = true
            } label: {
                Image(systemName: "quote.bubble")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(BemoGradient.accentButton))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("player.lyrics")
        }
    }

    private var progressBlock: some View {
        VStack(spacing: 8) {
            Slider(
                value: Binding(
                    get: { isScrubbing ? scrubValue : player.currentTime },
                    set: { scrubValue = $0 }
                ),
                in: 0...max(0.1, player.duration),
                onEditingChanged: { editing in
                    if editing {
                        isScrubbing = true
                        scrubValue = player.currentTime
                    } else {
                        player.seek(to: scrubValue)
                        isScrubbing = false
                    }
                }
            )
            .tint(BemoPalette.accentSoft)
            .accessibilityIdentifier("player.slider")

            HStack {
                Text(Formatters.time(isScrubbing ? scrubValue : player.currentTime))
                    .font(BemoFont.mono(11))
                    .foregroundStyle(BemoPalette.textPrimary)
                    .accessibilityIdentifier("player.elapsed")
                Spacer()
                if let track = player.currentTrack {
                    FactChip(text: track.technicalSummary)
                }
                Spacer()
                Text(Formatters.time(player.duration))
                    .font(BemoFont.mono(11))
                    .foregroundStyle(BemoPalette.textPrimary)
            }
        }
    }

    private var transport: some View {
        HStack(spacing: 16) {
            transportButton(systemImage: "backward.fill", identifier: "player.previous", size: 54) {
                player.previous()
            }
            Button {
                player.togglePlayPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 74, height: 74)
                    .background(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(BemoGradient.accentButton)
                            .shadow(color: BemoPalette.neonMagenta.opacity(0.45), radius: 18, y: 8)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("player.playPause")
            transportButton(systemImage: "forward.fill", identifier: "player.next", size: 54) {
                player.next()
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func transportButton(systemImage: String, identifier: String, size: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.32, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(BemoPalette.cardElevated)
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
                )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
    }

    private var secondaryControls: some View {
        HStack(spacing: 8) {
            Button {
                player.setShuffled(!player.queue.shuffled)
            } label: {
                Image(systemName: "shuffle")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(player.queue.shuffled ? BemoPalette.selectedChipText : BemoPalette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(player.queue.shuffled ? AnyShapeStyle(BemoPalette.selectedChipFill) : AnyShapeStyle(BemoPalette.cardElevated))
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("player.shuffle")

            Button {
                player.setRepeatMode(player.queue.repeatMode.next)
            } label: {
                Image(systemName: player.queue.repeatMode.systemImage)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(player.queue.repeatMode.isActive ? BemoPalette.accentSoft : BemoPalette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(BemoPalette.cardElevated)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("player.repeat")

            Button {
                if app.saveBookmarkNow() == nil {
                    app.showToast(app.t("bookmarks.need_track"))
                }
            } label: {
                Image(systemName: "bookmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(BemoPalette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(BemoPalette.cardElevated)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("player.bookmark")

            Button {
                if let track = player.currentTrack { app.toggleFavorite(track) }
            } label: {
                Image(systemName: isFavorite ? "heart.fill" : "heart")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(isFavorite ? BemoPalette.neonMagenta : BemoPalette.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(BemoPalette.cardElevated)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("player.favorite")

            Button {
                app.settings.setSpeed(nextSpeed)
                app.showToast("\(app.t("player.speed")) · \(speedLabel(app.settings.playbackSpeed))")
            } label: {
                Text(speedLabel(app.settings.playbackSpeed))
                    .font(BemoFont.mono(13))
                    .foregroundStyle(app.settings.playbackSpeed == 1 ? BemoPalette.textPrimary : BemoPalette.accentSoft)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(BemoPalette.cardElevated)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("player.speed")
        }
    }

    private static let speedSteps: [Double] = [1.0, 1.25, 1.5, 2.0, 0.75, 0.5]

    private var nextSpeed: Double {
        let current = app.settings.playbackSpeed
        let index = Self.speedSteps.firstIndex { abs($0 - current) < 0.001 } ?? 0
        return Self.speedSteps[(index + 1) % Self.speedSteps.count]
    }

    private func speedLabel(_ value: Double) -> String {
        let text = value == value.rounded() ? String(format: "%.0f", value) : String(format: "%g", value)
        return "\(text)×"
    }

    private var isFavorite: Bool {
        guard let track = player.currentTrack else { return false }
        return app.library.isFavorite(track)
    }
}
