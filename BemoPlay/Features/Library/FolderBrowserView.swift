import SwiftUI

/// The Folders tab: the library laid out the way the files are on disk, like the
/// Android app's folders tab.
struct FolderListView: View {
    @EnvironmentObject private var app: AppModel

    private var folders: [LibraryFolder] { FolderTree.build(from: app.library.tracks) }

    var body: some View {
        if folders.isEmpty {
            EmptyStateCard(
                title: app.t("folders.empty.title"),
                message: app.t("folders.empty.body"),
                systemImage: "folder"
            )
        } else {
            VStack(spacing: 8) {
                ForEach(folders) { folder in
                    NavigationLink {
                        FolderDetailView(folder: folder)
                    } label: {
                        FolderRow(folder: folder)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("folder.row.\(folder.name)")
                }
            }
        }
    }
}

struct FolderRow: View {
    @EnvironmentObject private var app: AppModel
    let folder: LibraryFolder

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "folder.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(BemoPalette.accentSoft)
                .frame(width: 40, height: 40)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(BemoPalette.cardElevated))
            VStack(alignment: .leading, spacing: 2) {
                Text(folder.name)
                    .font(BemoFont.label(14))
                    .foregroundStyle(BemoPalette.textPrimary)
                    .lineLimit(1)
                Text(app.trackCount(folder.totalSongCount))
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
}

struct FolderDetailView: View {
    @EnvironmentObject private var app: AppModel
    let folder: LibraryFolder

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(folder.name)
                        .font(BemoFont.title(22))
                        .foregroundStyle(BemoPalette.textPrimary)
                        .lineLimit(1)
                        .accessibilityIdentifier("folder.title")
                    Text(app.trackCount(folder.totalSongCount))
                        .font(BemoFont.caption(12))
                        .foregroundStyle(BemoPalette.textSecondary)
                }

                if !folder.folders.isEmpty {
                    VStack(spacing: 8) {
                        ForEach(folder.folders) { child in
                            NavigationLink {
                                FolderDetailView(folder: child)
                            } label: {
                                FolderRow(folder: child)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("folder.row.\(child.name)")
                        }
                    }
                }

                if !folder.tracks.isEmpty {
                    TrackList(tracks: folder.tracks)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .navigationBarTitleDisplayMode(.inline)
        .captureForUITest("04-folder")
    }
}
