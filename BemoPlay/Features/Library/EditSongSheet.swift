import SwiftUI

/// Edits the information the app shows for one file: title, artist, album, album
/// artist and genre. The edit is kept in the app's library and re-applied on every
/// scan; the audio file itself is not rewritten, which the screen says plainly.
struct EditSongSheet: View {
    @EnvironmentObject private var app: AppModel
    @Environment(\.dismiss) private var dismiss

    let track: Track

    @State private var title = ""
    @State private var artist = ""
    @State private var album = ""
    @State private var albumArtist = ""
    @State private var genre = ""
    @State private var isSaving = false

    var body: some View {
        BemoBackground {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text(app.t("edit.title"))
                            .font(BemoFont.title(20))
                            .foregroundStyle(BemoPalette.textPrimary)
                        Spacer()
                        CircleIconButton(systemImage: "xmark", accessibility: app.t("common.close")) {
                            dismiss()
                        }
                        .accessibilityIdentifier("edit.cancel")
                    }

                    Text(app.t("edit.body"))
                        .font(BemoFont.body(12))
                        .foregroundStyle(BemoPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    field("edit.title.field", app.t("edit.field.title"), $title)
                    field("edit.artist", app.t("edit.field.artist"), $artist)
                    field("edit.album", app.t("edit.field.album"), $album)
                    field("edit.albumArtist", app.t("edit.field.albumArtist"), $albumArtist)
                    field("edit.genre", app.t("edit.field.genre"), $genre)

                    HStack(spacing: 10) {
                        GradientPillButton(title: app.t("common.save"), systemImage: "checkmark", compact: true) {
                            save()
                        }
                        .accessibilityIdentifier("edit.save")

                        Button {
                            reset()
                        } label: {
                            Text(app.t("edit.reset"))
                                .font(BemoFont.label(12))
                                .foregroundStyle(BemoPalette.textSecondary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(Capsule().fill(BemoPalette.cardElevated))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("edit.reset")
                    }
                    .padding(.top, 4)
                }
                .padding(18)
            }
            .scrollIndicators(.hidden)
        }
        .captureForUITest("14-edit-song")
        .onAppear(perform: load)
    }

    private func field(_ identifier: String, _ label: String, _ text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(BemoFont.caption(11))
                .foregroundStyle(BemoPalette.textSecondary)
            TextField("", text: text)
                .font(BemoFont.body(14))
                .foregroundStyle(BemoPalette.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(BemoPalette.cardElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(BemoPalette.cardBorder, lineWidth: 1)
                        )
                )
                .accessibilityIdentifier(identifier)
        }
    }

    private func load() {
        title = track.title
        artist = track.artist
        album = track.album
        albumArtist = track.albumArtist
        genre = track.genre
    }

    private func save() {
        guard !isSaving else { return }
        isSaving = true
        let override = TrackOverride(
            title: title,
            artist: artist,
            album: album,
            albumArtist: albumArtist,
            genre: genre
        )
        Task {
            await app.library.saveOverride(override, for: track)
            isSaving = false
            app.editingTrack = nil
            dismiss()
            app.showToast(app.t("edit.saved"))
        }
    }

    private func reset() {
        guard !isSaving else { return }
        isSaving = true
        Task {
            await app.library.saveOverride(TrackOverride(), for: track)
            isSaving = false
            app.editingTrack = nil
            dismiss()
            app.showToast(app.t("edit.reset_done"))
        }
    }
}
