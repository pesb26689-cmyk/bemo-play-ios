import SwiftUI

struct SongRow: View {
    @EnvironmentObject private var app: AppModel
    let track: Track
    var showArtwork = true
    var onSelect: () -> Void

    private var isCurrent: Bool { app.player.currentTrack?.id == track.id }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onSelect) {
                HStack(spacing: 12) {
                    if showArtwork {
                        ArtworkView(data: app.library.artworkData(for: track), seed: track.displayAlbum, corner: 14)
                            .frame(width: 46, height: 46)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(track.title)
                            .font(BemoFont.label(14))
                            .foregroundStyle(isCurrent ? BemoPalette.accentSoft : BemoPalette.textPrimary)
                            .lineLimit(1)
                        Text(track.displayArtist)
                            .font(BemoFont.caption(11))
                            .foregroundStyle(BemoPalette.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    if isCurrent && app.player.isPlaying {
                        Image(systemName: "waveform")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(BemoPalette.neonMagenta)
                    }
                    Text(Formatters.time(track.duration))
                        .font(BemoFont.mono(11))
                        .foregroundStyle(BemoPalette.textTertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("song.row.\(track.title)")

            menu
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(isCurrent ? BemoPalette.cardElevated : Color.clear)
        )
    }

    private var menu: some View {
        Menu {
            Button {
                app.player.addToQueueNext([track.id])
                app.showToast(app.t("queue.next_up"))
            } label: {
                Label(app.t("queue.next_up"), systemImage: "text.line.first.and.arrowtriangle.forward")
            }
            Button {
                app.player.appendToQueue([track.id])
                app.showToast(app.t("playlist.added"))
            } label: {
                Label(app.t("player.queue"), systemImage: "text.append")
            }
            Button {
                app.toggleFavorite(track)
            } label: {
                Label(app.t("player.favorite"), systemImage: app.library.isFavorite(track) ? "heart.fill" : "heart")
            }
            Button {
                app.showLyrics = true
                app.player.play(trackID: track.id)
            } label: {
                Label(app.t("lyrics.title"), systemImage: "quote.bubble")
            }
            Menu {
                ForEach(app.playlists.playlists) { playlist in
                    Button(playlist.name) {
                        let added = app.playlists.add(trackID: track.id, to: playlist)
                        app.showToast(added ? app.t("playlist.added") : app.t("playlist.already_added"))
                    }
                }
                Button {
                    let playlist = app.playlists.create(name: track.displayAlbum, trackIDs: [track.id])
                    app.showToast("\(app.t("playlist.created")) · \(playlist.name)")
                } label: {
                    Label(app.t("playlist.new"), systemImage: "plus")
                }
            } label: {
                Label(app.t("playlist.add_to"), systemImage: "text.badge.plus")
            }
            Button {
                app.beginEditing(track)
            } label: {
                Label(app.t("edit.info"), systemImage: "pencil")
            }
            Divider()
            Button(role: .destructive) {
                app.library.delete(track)
            } label: {
                Label(app.t("common.delete"), systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(BemoPalette.textSecondary)
                .frame(width: 30, height: 30)
                .background(Circle().fill(BemoPalette.cardElevated.opacity(0.9)))
        }
        .accessibilityIdentifier("song.menu.\(track.title)")
    }
}

struct TrackList: View {
    @EnvironmentObject private var app: AppModel
    let tracks: [Track]
    var showArtwork = true

    var body: some View {
        VStack(spacing: 2) {
            ForEach(tracks) { track in
                SongRow(track: track, showArtwork: showArtwork) {
                    app.play(track: track)
                }
            }
        }
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: BemoRadius.card, style: .continuous)
                .fill(BemoPalette.card.opacity(0.75))
                .overlay(
                    RoundedRectangle(cornerRadius: BemoRadius.card, style: .continuous)
                        .strokeBorder(BemoPalette.cardBorder, lineWidth: 1)
                )
        )
    }
}

struct MiniPlayerBar: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        HStack(spacing: 12) {
            Button {
                app.showNowPlaying = true
            } label: {
                HStack(spacing: 12) {
                    if let track = app.player.currentTrack {
                        ArtworkView(data: app.library.artworkData(for: track), seed: track.displayAlbum, corner: 12)
                            .frame(width: 40, height: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.title)
                                .font(BemoFont.label(13))
                                .foregroundStyle(BemoPalette.textPrimary)
                                .lineLimit(1)
                            Text(track.displayArtist)
                                .font(BemoFont.caption(10))
                                .foregroundStyle(BemoPalette.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                app.player.togglePlayPause()
            } label: {
                Image(systemName: app.player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(BemoGradient.accentButton))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("mini.playPause")

            Button {
                app.player.next()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(BemoPalette.textPrimary)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("mini.next")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(BemoPalette.cardGlass)
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(BemoGradient.glassBorder, lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.4), radius: 16, y: 6)
        )
    }
}
