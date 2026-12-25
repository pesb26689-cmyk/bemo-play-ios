import SwiftUI

/// The duplicate finder: groups tracks that are the same song and lets the user keep
/// the best copy and delete the rest, like the Android app's duplicates screen.
struct DuplicatesView: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var pendingGroup: DuplicateFinder.Group?

    private var groups: [DuplicateFinder.Group] { DuplicateFinder.groups(in: app.library.tracks) }

    var body: some View {
        BemoBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text(app.t("duplicates.title"))
                            .font(BemoFont.title(22))
                            .foregroundStyle(BemoPalette.textPrimary)
                        Spacer()
                        CircleIconButton(systemImage: "xmark", accessibility: app.t("common.close")) {
                            dismiss()
                        }
                        .accessibilityIdentifier("duplicates.close")
                    }

                    Text(app.t("duplicates.body"))
                        .font(BemoFont.body(12))
                        .foregroundStyle(BemoPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if groups.isEmpty {
                        EmptyStateCard(
                            title: app.t("duplicates.empty.title"),
                            message: app.t("duplicates.empty.body"),
                            systemImage: "square.on.square"
                        )
                        .accessibilityIdentifier("duplicates.empty")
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
        .captureForUITest("12-duplicates")
        .alert(
            app.t("duplicates.confirm"),
            isPresented: Binding(
                get: { pendingGroup != nil },
                set: { if !$0 { pendingGroup = nil } }
            )
        ) {
            Button(app.t("duplicates.keep"), role: .destructive) {
                if let group = pendingGroup { deleteExtras(in: group) }
                pendingGroup = nil
            }
            Button(app.t("common.cancel"), role: .cancel) {
                pendingGroup = nil
            }
        } message: {
            Text(app.t("duplicates.confirm.body"))
        }
    }

    private func card(_ group: DuplicateFinder.Group) -> some View {
        BemoGlowCard(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.title)
                            .font(BemoFont.label(14))
                            .foregroundStyle(BemoPalette.textPrimary)
                            .lineLimit(1)
                            .accessibilityIdentifier("duplicates.group.\(group.title)")
                        Text(group.artist)
                            .font(BemoFont.caption(11))
                            .foregroundStyle(BemoPalette.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer()
                    Text(app.trackCount(group.tracks.count))
                        .font(BemoFont.mono(10))
                        .foregroundStyle(BemoPalette.textTertiary)
                }

                ForEach(group.tracks) { track in
                    HStack(spacing: 8) {
                        Text(track.relativePath)
                            .font(BemoFont.mono(10))
                            .foregroundStyle(BemoPalette.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer(minLength: 6)
                        Text("\(track.fileFormat) · \(Formatters.fileSize(track.fileSize)) · \(Formatters.time(track.duration))")
                            .font(BemoFont.mono(10))
                            .foregroundStyle(BemoPalette.textTertiary)
                            .lineLimit(1)
                    }
                }

                Button {
                    pendingGroup = group
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "trash")
                            .font(.system(size: 11, weight: .bold))
                        Text(app.t("duplicates.keep"))
                            .font(BemoFont.label(12))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(BemoGradient.accentButton.opacity(0.9)))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("duplicates.delete.\(group.title)")
            }
        }
    }

    private func deleteExtras(in group: DuplicateFinder.Group) {
        guard let keeper = DuplicateFinder.keeper(in: group) else { return }
        var removed = 0
        for track in group.tracks where track.id != keeper.id {
            app.library.delete(track)
            app.bookmarks.removeAll(trackID: track.id)
            removed += 1
        }
        app.showToast(app.tf("duplicates.deleted", removed))
    }
}
