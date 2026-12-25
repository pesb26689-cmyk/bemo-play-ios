import SwiftUI

struct AlbumDetailView: View {
    @EnvironmentObject private var app: AppModel
    let album: Album

    var body: some View {
        BemoBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        ArtworkView(data: app.library.artworkData(for: album), seed: album.title, corner: 18)
                            .frame(width: 96, height: 96)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(album.title)
                                .font(BemoFont.title(20))
                                .foregroundStyle(BemoPalette.textPrimary)
                            Text(album.albumArtist)
                                .font(BemoFont.caption(12))
                                .foregroundStyle(BemoPalette.textSecondary)
                            Text(app.tf("album.song_count", album.tracks.count))
                                .font(BemoFont.mono(11))
                                .foregroundStyle(BemoPalette.textTertiary)
                        }
                        Spacer()
                    }
                    GradientPillButton(title: app.t("album.play_all"), systemImage: "play.fill") {
                        app.play(tracks: album.tracks)
                    }
                    TrackList(tracks: album.tracks, showArtwork: false)
                }
                .padding(18)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(album.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ArtistDetailView: View {
    @EnvironmentObject private var app: AppModel
    let artist: Artist

    var body: some View {
        BemoBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle().fill(BemoGradient.brand)
                            Image(systemName: "person.fill")
                                .font(.system(size: 26, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        .frame(width: 76, height: 76)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(artist.name)
                                .font(BemoFont.title(20))
                                .foregroundStyle(BemoPalette.textPrimary)
                            Text(app.tf("album.song_count", artist.songCount))
                                .font(BemoFont.caption(12))
                                .foregroundStyle(BemoPalette.textSecondary)
                        }
                        Spacer()
                    }
                    GradientPillButton(title: app.t("album.play_all"), systemImage: "play.fill") {
                        app.play(tracks: artist.tracks)
                    }
                    if !artist.albums.isEmpty {
                        SectionHeader(title: app.t("artist.albums"))
                        ForEach(artist.albums) { album in
                            NavigationLink {
                                AlbumDetailView(album: album)
                            } label: {
                                AlbumRow(album: album)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    SectionHeader(title: app.t("artist.songs"))
                    TrackList(tracks: artist.tracks)
                }
                .padding(18)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(artist.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct GenreDetailView: View {
    @EnvironmentObject private var app: AppModel
    let genre: Genre

    var body: some View {
        BemoBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(genre.name)
                        .font(BemoFont.title(22))
                        .foregroundStyle(BemoPalette.textPrimary)
                    GradientPillButton(title: app.t("album.play_all"), systemImage: "play.fill") {
                        app.play(tracks: genre.tracks)
                    }
                    TrackList(tracks: genre.tracks)
                }
                .padding(18)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(genre.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PlaylistDetailView: View {
    @EnvironmentObject private var app: AppModel
    let playlistID: String
    @State private var showRename = false
    @State private var draftName = ""

    private var playlist: Playlist? { app.playlists.playlist(id: playlistID) }

    var body: some View {
        BemoBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let playlist {
                        HStack(spacing: 14) {
                            Image(systemName: "music.note.list")
                                .font(.system(size: 26, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 76, height: 76)
                                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(BemoGradient.brand))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(playlist.name)
                                    .font(BemoFont.title(20))
                                    .foregroundStyle(BemoPalette.textPrimary)
                                Text(app.tf("album.song_count", playlist.trackIDs.count))
                                    .font(BemoFont.caption(12))
                                    .foregroundStyle(BemoPalette.textSecondary)
                            }
                            Spacer()
                            Menu {
                                Button(app.t("common.rename")) {
                                    draftName = playlist.name
                                    showRename = true
                                }
                                Button(app.t("common.delete"), role: .destructive) {
                                    app.playlists.delete(playlist)
                                }
                            } label: {
                                Image(systemName: "ellipsis")
                                    .foregroundStyle(BemoPalette.textSecondary)
                                    .frame(width: 34, height: 34)
                                    .background(Circle().fill(BemoPalette.cardElevated))
                            }
                        }

                        let tracks = app.library.tracks(ids: playlist.trackIDs)
                        if tracks.isEmpty {
                            EmptyStateCard(
                                title: app.t("playlist.empty"),
                                message: app.t("playlist.empty.body"),
                                systemImage: "music.note.list"
                            )
                        } else {
                            GradientPillButton(title: app.t("album.play_all"), systemImage: "play.fill") {
                                app.play(tracks: tracks)
                            }
                            TrackList(tracks: tracks)
                        }
                    } else {
                        EmptyStateCard(
                            title: app.t("playlist.empty"),
                            message: app.t("playlist.empty.body"),
                            systemImage: "music.note.list"
                        )
                    }
                }
                .padding(18)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle(playlist?.name ?? app.t("library.tab.playlists"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(app.t("common.rename"), isPresented: $showRename) {
            TextField(app.t("playlist.name_placeholder"), text: $draftName)
            Button(app.t("common.cancel"), role: .cancel) {}
            Button(app.t("common.save")) {
                if let playlist { app.playlists.rename(playlist, to: draftName) }
            }
        }
    }
}
