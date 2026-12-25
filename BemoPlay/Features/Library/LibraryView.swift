import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var app: AppModel
    @State private var tab: LibraryTab = .songs
    @State private var showCreatePlaylist = false
    @State private var newPlaylistName = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    chips
                    controls
                    content
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .navigationBarHidden(true)
            .captureForUITest("03-library")
            .alert(app.t("playlist.new"), isPresented: $showCreatePlaylist) {
                TextField(app.t("playlist.name_placeholder"), text: $newPlaylistName)
                Button(app.t("common.cancel"), role: .cancel) { newPlaylistName = "" }
                Button(app.t("common.save")) {
                    let playlist = app.playlists.create(name: newPlaylistName)
                    newPlaylistName = ""
                    app.showToast("\(app.t("playlist.created")) · \(playlist.name)")
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            // Title first: in Arabic the whole row mirrors, so the title lands on the
            // right and the buttons on the left, exactly like the Android app.
            Text(app.t("library.title"))
                .font(BemoFont.title(24))
                .foregroundStyle(BemoPalette.textPrimary)
                .accessibilityIdentifier("library.title")
            Spacer()
            CircleIconButton(systemImage: "arrow.down.doc", accessibility: app.t("library.import")) {
                app.showImporter = true
            }
            .accessibilityIdentifier("library.import")
            CircleIconButton(systemImage: "arrow.clockwise", accessibility: app.t("library.rescan")) {
                app.rescan()
            }
            .accessibilityIdentifier("library.rescan")
        }
    }

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(LibraryTab.allCases) { item in
                    BemoChip(title: app.t(item.titleKey), selected: tab == item) {
                        withAnimation(.easeInOut(duration: 0.15)) { tab = item }
                    }
                    .accessibilityIdentifier("library.tab.\(item.rawValue)")
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }

    private var controls: some View {
        HStack(spacing: 10) {
            if !app.library.tracks.isEmpty {
                GradientPillButton(title: app.t("library.shuffle"), systemImage: "shuffle", compact: true) {
                    app.shuffleAll()
                }
                .accessibilityIdentifier("library.shuffle")
            }
            Spacer()
            Menu {
                ForEach(LibrarySort.allCases) { sort in
                    Button {
                        app.settings.sortOrder = sort
                    } label: {
                        Label(app.t(sort.titleKey), systemImage: app.settings.sortOrder == sort ? "checkmark" : "")
                    }
                }
            } label: {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(BemoPalette.textPrimary)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(BemoPalette.cardElevated))
            }
            .accessibilityIdentifier("library.sort")
        }
    }

    @ViewBuilder private var content: some View {
        if app.library.tracks.isEmpty && app.library.isScanning {
            HStack(spacing: 10) {
                ProgressView().tint(BemoPalette.accentSoft)
                Text(app.t("library.scanning"))
                    .font(BemoFont.body(13))
                    .foregroundStyle(BemoPalette.textSecondary)
            }
            .padding(.vertical, 18)
        } else {
            tabContent
        }
    }

    @ViewBuilder private var tabContent: some View {
        switch tab {
        case .songs:
            if sortedTracks.isEmpty {
                emptyLibrary
            } else {
                TrackList(tracks: sortedTracks)
            }
        case .albums:
            if app.library.albums.isEmpty {
                emptyLibrary
            } else {
                VStack(spacing: 8) {
                    ForEach(app.library.albums) { album in
                        NavigationLink {
                            AlbumDetailView(album: album)
                        } label: {
                            AlbumRow(album: album)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        case .artists:
            VStack(spacing: 8) {
                ForEach(app.library.artists) { artist in
                    NavigationLink {
                        ArtistDetailView(artist: artist)
                    } label: {
                        ArtistRow(artist: artist)
                    }
                    .buttonStyle(.plain)
                }
            }
        case .playlists:
            playlistsTab
        case .folders:
            FolderListView()
        case .genres:
            VStack(spacing: 8) {
                ForEach(app.library.genres) { genre in
                    NavigationLink {
                        GenreDetailView(genre: genre)
                    } label: {
                        HStack {
                            Text(genre.name)
                                .font(BemoFont.label(14))
                                .foregroundStyle(BemoPalette.textPrimary)
                            Spacer()
                            Text(app.trackCount(genre.tracks.count))
                                .font(BemoFont.caption(11))
                                .foregroundStyle(BemoPalette.textSecondary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(BemoPalette.card.opacity(0.75))
                                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        case .favorites:
            if app.library.favoriteTracks.isEmpty {
                EmptyStateCard(
                    title: app.t("library.empty.favorites"),
                    message: app.t("library.empty.favorites.body"),
                    systemImage: "heart"
                )
            } else {
                TrackList(tracks: app.library.favoriteTracks)
            }
        }
    }

    private var playlistsTab: some View {
        VStack(spacing: 10) {
            Button {
                showCreatePlaylist = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .bold))
                    Text(app.t("playlist.new"))
                        .font(BemoFont.label(14))
                    Spacer()
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(BemoGradient.accentButton.opacity(0.9))
                )
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("library.newPlaylist")

            if app.playlists.playlists.isEmpty {
                EmptyStateCard(
                    title: app.t("library.empty.playlists"),
                    message: app.t("library.empty.playlists.body"),
                    systemImage: "music.note.list"
                )
            } else {
                ForEach(app.playlists.playlists) { playlist in
                    NavigationLink {
                        PlaylistDetailView(playlistID: playlist.id)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "music.note.list")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(BemoPalette.accentSoft)
                                .frame(width: 40, height: 40)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(BemoPalette.cardElevated))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(playlist.name)
                                    .font(BemoFont.label(14))
                                    .foregroundStyle(BemoPalette.textPrimary)
                                    .lineLimit(1)
                                Text(app.trackCount(playlist.trackIDs.count))
                                    .font(BemoFont.caption(11))
                                    .foregroundStyle(BemoPalette.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.forward")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(BemoPalette.textTertiary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(BemoPalette.card.opacity(0.75))
                                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("playlist.row.\(playlist.name)")
                }
            }
        }
    }

    private var emptyLibrary: some View {
        EmptyStateCard(
            title: app.t("library.empty.title"),
            message: app.t("library.empty.body"),
            systemImage: "music.note.list",
            primaryTitle: app.t("library.import"),
            primaryAction: { app.showImporter = true }
        )
    }

    private var sortedTracks: [Track] {
        let tracks = app.library.tracks
        switch app.settings.sortOrder {
        case .title:
            return tracks.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .artist:
            return tracks.sorted { $0.displayArtist.localizedCaseInsensitiveCompare($1.displayArtist) == .orderedAscending }
        case .album:
            return tracks.sorted { $0.displayAlbum.localizedCaseInsensitiveCompare($1.displayAlbum) == .orderedAscending }
        case .dateAdded:
            return tracks.sorted { $0.dateAdded > $1.dateAdded }
        case .duration:
            return tracks.sorted { $0.duration > $1.duration }
        }
    }
}

struct AlbumRow: View {
    @EnvironmentObject private var app: AppModel
    let album: Album

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(data: app.library.artworkData(for: album), seed: album.title, corner: 14)
                .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 3) {
                Text(album.title)
                    .font(BemoFont.label(14))
                    .foregroundStyle(BemoPalette.textPrimary)
                    .lineLimit(1)
                Text(album.albumArtist)
                    .font(BemoFont.caption(11))
                    .foregroundStyle(BemoPalette.textSecondary)
                    .lineLimit(1)
            }
            Spacer()
            Text(app.trackCount(album.tracks.count))
                .font(BemoFont.mono(10))
                .foregroundStyle(BemoPalette.textTertiary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(BemoPalette.card.opacity(0.75))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
        )
    }
}

struct ArtistRow: View {
    @EnvironmentObject private var app: AppModel
    let artist: Artist

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(BemoGradient.brand.opacity(0.85))
                Image(systemName: "person.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 3) {
                Text(artist.name)
                    .font(BemoFont.label(14))
                    .foregroundStyle(BemoPalette.textPrimary)
                    .lineLimit(1)
                Text(app.trackCount(artist.songCount))
                    .font(BemoFont.caption(11))
                    .foregroundStyle(BemoPalette.textSecondary)
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(BemoPalette.card.opacity(0.75))
                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
        )
    }
}
