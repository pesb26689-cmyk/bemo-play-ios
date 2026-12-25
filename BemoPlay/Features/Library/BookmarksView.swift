import SwiftUI

/// Saved positions per track: tap one to jump back to that moment.
struct BookmarksView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    private var groups: [BookmarkGroup] { app.bookmarks.groups() }

    var body: some View {
        BemoBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text(app.t("bookmarks.title"))
                            .font(BemoFont.title(22))
                            .foregroundStyle(BemoPalette.textPrimary)
                        Spacer()
                        CircleIconButton(systemImage: "xmark", accessibility: app.t("common.close")) {
                            dismiss()
                        }
                        .accessibilityIdentifier("bookmarks.close")
                    }

                    if groups.isEmpty {
                        EmptyStateCard(
                            title: app.t("bookmarks.empty.title"),
                            message: app.t("bookmarks.empty.body"),
                            systemImage: "bookmark"
                        )
                        .accessibilityIdentifier("bookmarks.empty")
                    } else {
                        ForEach(groups) { group in
                            card(group)
                        }
                    }
                }
                .padding(18)
            }
            .scrollIndicators(.hidden)
        }
        .captureForUITest("13-bookmarks")
    }

    private func card(_ group: BookmarkGroup) -> some View {
        let track = app.library.track(id: group.trackID)
        return BemoGlowCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    ArtworkView(
                        data: track.flatMap { app.library.artworkData(for: $0) },
                        seed: track?.displayAlbum ?? group.trackID,
                        corner: 12
                    )
                    .frame(width: 40, height: 40)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(track?.title ?? app.t("bookmarks.missing_track"))
                            .font(BemoFont.label(14))
                            .foregroundStyle(BemoPalette.textPrimary)
                            .lineLimit(1)
                            .accessibilityIdentifier("bookmarks.group.\(track?.title ?? group.trackID)")
                        Text(track?.displayArtist ?? "")
                            .font(BemoFont.caption(11))
                            .foregroundStyle(BemoPalette.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Text(app.trackCount(group.bookmarks.count))
                        .font(BemoFont.mono(10))
                        .foregroundStyle(BemoPalette.textTertiary)
                }

                ForEach(Array(group.bookmarks.enumerated()), id: \.element.id) { index, bookmark in
                    HStack(spacing: 10) {
                        Button {
                            // The player is presented from the root view, so let this
                            // sheet finish closing before the player opens.
                            dismiss()
                            Task { @MainActor in
                                try? await Task.sleep(nanoseconds: 350_000_000)
                                app.playBookmark(bookmark)
                            }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "play.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(BemoPalette.accentSoft)
                                    .frame(width: 28, height: 28)
                                    .background(Circle().fill(BemoPalette.cardElevated))
                                Text(bookmark.label)
                                    .font(BemoFont.label(12))
                                    .foregroundStyle(BemoPalette.textPrimary)
                                    .lineLimit(1)
                                Spacer()
                                Text(Formatters.time(bookmark.position))
                                    .font(BemoFont.mono(11))
                                    .foregroundStyle(BemoPalette.textSecondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("bookmarks.row.\(track?.title ?? group.trackID).\(index)")

                        Button {
                            app.bookmarks.remove(bookmark)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(BemoPalette.textTertiary)
                                .frame(width: 28, height: 28)
                                .background(Circle().fill(BemoPalette.cardElevated))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("bookmarks.remove.\(track?.title ?? group.trackID).\(index)")
                    }
                }
            }
        }
    }
}
