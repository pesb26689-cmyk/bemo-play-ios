import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var app: AppModel
    @State private var filter: HomeFilter = .all

    enum HomeFilter: String, CaseIterable, Identifiable {
        case all, playlists, albums, artists
        var id: String { rawValue }
        var titleKey: String { "home.filter.\(rawValue)" }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    greeting
                    mixCard
                    filterChips
                    content
                    dailyMixBanner
                    recentSection
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)
            .background(Color.clear)
            .navigationBarHidden(true)
            .captureForUITest("01-home")
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            CircleIconButton(systemImage: "line.3.horizontal", accessibility: app.t("settings.title")) {
                app.showSettings = true
            }
            .accessibilityIdentifier("home.settings")
            Spacer()
            CircleIconButton(systemImage: "magnifyingglass", accessibility: app.t("nav.search")) {
                app.tab = .search
            }
            .accessibilityIdentifier("home.search")
            CircleIconButton(systemImage: "square.and.arrow.down", accessibility: app.t("library.import")) {
                app.showImporter = true
            }
            .accessibilityIdentifier("home.import")
            CircleIconButton(systemImage: "chart.bar.fill", accessibility: app.t("stats.title")) {
                app.showStats = true
            }
            .accessibilityIdentifier("home.stats")
        }
    }

    private var greeting: some View {
        HStack(spacing: 12) {
            Image("BemoLogo")
                .resizable()
                .scaledToFill()
                .frame(width: 44, height: 44)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
            VStack(alignment: .leading, spacing: 2) {
                Text(app.t("home.greeting.title"))
                    .font(BemoFont.caption(11))
                    .foregroundStyle(BemoPalette.accentSoft)
                Text(app.t("home.greeting.subtitle"))
                    .font(BemoFont.title(20))
                    .foregroundStyle(BemoPalette.textPrimary)
            }
            Spacer()
        }
    }

    private var mixCard: some View {
        BemoGlowCard(glow: BemoPalette.neonViolet, padding: 18) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(app.t("home.mix.title"))
                        .font(BemoFont.title(19))
                        .foregroundStyle(BemoPalette.textPrimary)
                    Text(app.t("home.mix.subtitle"))
                        .font(BemoFont.caption(12))
                        .foregroundStyle(BemoPalette.textSecondary)
                }
                Spacer()
                Button {
                    app.shuffleAll()
                } label: {
                    Image(systemName: "shuffle")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .background(Circle().fill(BemoGradient.accentButton))
                        .shadow(color: BemoPalette.neonMagenta.opacity(0.4), radius: 14, y: 4)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("home.shuffle")
                .disabled(app.library.tracks.isEmpty)
            }
        }
    }

    private var filterChips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(HomeFilter.allCases) { item in
                    BemoChip(title: app.t(item.titleKey), selected: filter == item) {
                        withAnimation(.easeInOut(duration: 0.15)) { filter = item }
                    }
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder private var content: some View {
        if app.library.tracks.isEmpty && app.library.isScanning {
            HStack(spacing: 10) {
                ProgressView().tint(BemoPalette.accentSoft)
                Text(app.t("library.scanning"))
                    .font(BemoFont.body(13))
                    .foregroundStyle(BemoPalette.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 18)
        } else if app.library.tracks.isEmpty {
            EmptyStateCard(
                title: app.t("library.empty.title"),
                message: app.t("library.empty.body"),
                systemImage: "music.note.list",
                primaryTitle: app.t("library.import"),
                primaryAction: { app.showImporter = true }
            )
        } else {
            switch filter {
            case .all:
                TrackList(tracks: Array(app.library.tracks.prefix(4)))
            case .playlists:
                playlistPreview
            case .albums:
                albumPreview
            case .artists:
                artistPreview
            }
        }
    }

    private var playlistPreview: some View {
        Group {
            if app.playlists.playlists.isEmpty {
                EmptyStateCard(
                    title: app.t("library.empty.playlists"),
                    message: app.t("library.empty.playlists.body"),
                    systemImage: "music.note.list"
                )
            } else {
                VStack(spacing: 8) {
                    ForEach(app.playlists.playlists.prefix(4)) { playlist in
                        NavigationLink {
                            PlaylistDetailView(playlistID: playlist.id)
                        } label: {
                            listRow(title: playlist.name, subtitle: app.tf("album.song_count", playlist.trackIDs.count), systemImage: "music.note.list")
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var albumPreview: some View {
        VStack(spacing: 8) {
            ForEach(app.library.albums.prefix(4)) { album in
                NavigationLink {
                    AlbumDetailView(album: album)
                } label: {
                    listRow(title: album.title, subtitle: album.albumArtist, systemImage: "square.stack")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var artistPreview: some View {
        VStack(spacing: 8) {
            ForEach(app.library.artists.prefix(4)) { artist in
                NavigationLink {
                    ArtistDetailView(artist: artist)
                } label: {
                    listRow(title: artist.name, subtitle: app.tf("album.song_count", artist.songCount), systemImage: "person")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func listRow(title: String, subtitle: String, systemImage: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(BemoPalette.accentSoft)
                .frame(width: 40, height: 40)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(BemoPalette.cardElevated))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(BemoFont.label(14))
                    .foregroundStyle(BemoPalette.textPrimary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(BemoFont.caption(11))
                    .foregroundStyle(BemoPalette.textSecondary)
                    .lineLimit(1)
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

    private var dailyMixBanner: some View {
        Button {
            app.shuffleAll()
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(app.t("home.daily_mix.title"))
                        .font(BemoFont.label(13))
                        .foregroundStyle(BemoPalette.bannerText)
                    Text(app.t("home.daily_mix.subtitle"))
                        .font(BemoFont.caption(11))
                        .foregroundStyle(BemoPalette.bannerText.opacity(0.75))
                }
                Spacer()
                Image(systemName: "music.note")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(BemoPalette.bannerText)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Color.white.opacity(0.35)))
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: BemoRadius.banner, style: .continuous)
                    .fill(BemoGradient.banner)
                    .shadow(color: BemoPalette.bannerPink.opacity(0.25), radius: 18, y: 8)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home.dailyMix")
        .disabled(app.library.tracks.isEmpty)
    }

    @ViewBuilder private var recentSection: some View {
        if !app.library.tracks.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                SectionHeader(
                    title: app.t("home.recently_played"),
                    actionTitle: app.t("nav.library"),
                    action: { app.tab = .library }
                )
                TrackList(tracks: recentTracks)
            }
        }
    }

    private var recentTracks: [Track] {
        let ids = app.stats.stats.recentlyPlayed
        let resolved = app.library.tracks(ids: ids)
        if resolved.isEmpty {
            return Array(app.library.tracks.sorted { $0.dateAdded > $1.dateAdded }.prefix(3))
        }
        return Array(resolved.prefix(3))
    }
}
