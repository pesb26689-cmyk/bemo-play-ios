import SwiftUI

struct SearchView: View {
    @EnvironmentObject private var app: AppModel
    @State private var query = ""

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var matchingTracks: [Track] {
        guard !trimmed.isEmpty else { return [] }
        return app.library.tracks.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed) ||
            $0.displayArtist.localizedCaseInsensitiveContains(trimmed) ||
            $0.displayAlbum.localizedCaseInsensitiveContains(trimmed)
        }
    }

    private var matchingAlbums: [Album] {
        guard !trimmed.isEmpty else { return [] }
        return app.library.albums.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed) || $0.albumArtist.localizedCaseInsensitiveContains(trimmed)
        }
    }

    private var matchingArtists: [Artist] {
        guard !trimmed.isEmpty else { return [] }
        return app.library.artists.filter { $0.name.localizedCaseInsensitiveContains(trimmed) }
    }

    var body: some View {
        NavigationStack {
            BemoBackground {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(app.t("search.title"))
                            .font(BemoFont.title(24))
                            .foregroundStyle(BemoPalette.textPrimary)

                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(BemoPalette.textTertiary)
                            TextField("", text: $query, prompt: Text(app.t("search.placeholder")))
                                .font(BemoFont.body(14))
                                .foregroundStyle(BemoPalette.textPrimary)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)
                                .accessibilityIdentifier("search.field")
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(BemoPalette.cardElevated)
                                .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
                        )

                        if trimmed.isEmpty {
                            EmptyStateCard(
                                title: app.t("search.title"),
                                message: app.t("search.placeholder"),
                                systemImage: "magnifyingglass"
                            )
                        } else if matchingTracks.isEmpty && matchingAlbums.isEmpty && matchingArtists.isEmpty {
                            EmptyStateCard(
                                title: app.t("search.empty"),
                                message: app.t("search.empty.body"),
                                systemImage: "magnifyingglass"
                            )
                        } else {
                            if !matchingTracks.isEmpty {
                                SectionHeader(title: app.t("search.songs"))
                                TrackList(tracks: matchingTracks)
                            }
                            if !matchingAlbums.isEmpty {
                                SectionHeader(title: app.t("search.albums"))
                                VStack(spacing: 8) {
                                    ForEach(matchingAlbums) { album in
                                        NavigationLink {
                                            AlbumDetailView(album: album)
                                        } label: {
                                            AlbumRow(album: album)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                            if !matchingArtists.isEmpty {
                                SectionHeader(title: app.t("search.artists"))
                                VStack(spacing: 8) {
                                    ForEach(matchingArtists) { artist in
                                        NavigationLink {
                                            ArtistDetailView(artist: artist)
                                        } label: {
                                            ArtistRow(artist: artist)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                    .padding(18)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
            }
            .navigationBarHidden(true)
            .captureForUITest("04-search")
        }
    }
}

struct QueueView: View {
    @EnvironmentObject private var app: AppModel

    var body: some View {
        BemoBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text(app.t("player.queue"))
                            .font(BemoFont.title(20))
                            .foregroundStyle(BemoPalette.textPrimary)
                        Spacer()
                        Button(app.t("queue.clear")) {
                            app.player.clearQueue()
                        }
                        .font(BemoFont.label(12))
                        .foregroundStyle(BemoPalette.accentSoft)
                    }

                    if let current = app.player.currentTrack {
                        SectionHeader(title: app.t("queue.now_playing"))
                        SongRow(track: current, showArtwork: true) {
                            app.player.play(trackID: current.id)
                        }
                    }

                    let upcoming = app.library.tracks(ids: app.player.queue.upcoming)
                    if upcoming.isEmpty {
                        EmptyStateCard(
                            title: app.t("queue.empty"),
                            message: app.t("player.no_track.body"),
                            systemImage: "list.bullet"
                        )
                    } else {
                        SectionHeader(title: app.t("queue.next_up"))
                        TrackList(tracks: upcoming)
                    }
                }
                .padding(18)
            }
            .scrollIndicators(.hidden)
        }
        .captureForUITest("06-queue")
    }
}

struct StatsView: View {
    @EnvironmentObject private var app: AppModel

    private var topTracks: [Track] {
        app.stats.topTracks(limit: 5).compactMap { app.library.track(id: $0.trackID) }
    }

    struct ArtistPlays: Identifiable {
        var id: String { name }
        let name: String
        let plays: Int
    }

    private var topArtists: [ArtistPlays] {
        var counts: [String: Int] = [:]
        for entry in app.stats.stats.tracks where entry.value.playCount > 0 {
            guard let track = app.library.track(id: entry.key) else { continue }
            counts[track.displayArtist, default: 0] += entry.value.playCount
        }
        return counts.sorted { $0.value > $1.value }.prefix(5).map { ArtistPlays(name: $0.key, plays: $0.value) }
    }

    var body: some View {
        BemoBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(app.t("stats.title"))
                        .font(BemoFont.title(22))
                        .foregroundStyle(BemoPalette.textPrimary)

                    HStack(spacing: 12) {
                        statCard(title: app.t("stats.total_time"), value: Formatters.longDuration(app.stats.stats.totalSeconds))
                        statCard(title: app.t("stats.plays"), value: "\(app.stats.stats.tracks.values.reduce(0) { $0 + $1.playCount })")
                    }

                    if topTracks.isEmpty {
                        EmptyStateCard(
                            title: app.t("stats.empty"),
                            message: app.t("stats.empty.body"),
                            systemImage: "chart.bar"
                        )
                    } else {
                        SectionHeader(title: app.t("stats.top_songs"))
                        TrackList(tracks: topTracks)
                        SectionHeader(title: app.t("stats.top_artists"))
                        VStack(spacing: 8) {
                            ForEach(topArtists) { entry in
                                HStack {
                                    Text(entry.name)
                                        .font(BemoFont.label(14))
                                        .foregroundStyle(BemoPalette.textPrimary)
                                    Spacer()
                                    Text("\(entry.plays)")
                                        .font(BemoFont.mono(12))
                                        .foregroundStyle(BemoPalette.textSecondary)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 11)
                                .background(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .fill(BemoPalette.card.opacity(0.75))
                                )
                            }
                        }
                    }
                }
                .padding(18)
            }
            .scrollIndicators(.hidden)
        }
        .captureForUITest("07-stats")
    }

    private func statCard(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(BemoFont.caption(11))
                .foregroundStyle(BemoPalette.textSecondary)
            Text(value)
                .font(BemoFont.title(20))
                .foregroundStyle(BemoPalette.textPrimary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(BemoPalette.card)
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(BemoPalette.cardBorder, lineWidth: 1))
        )
    }
}
