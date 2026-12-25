import Foundation

/// Playlists, persisted as JSON in Application Support.
@MainActor
final class PlaylistStore: ObservableObject {
    @Published private(set) var playlists: [Playlist] = []

    private let fileURL: URL

    init(fileURL: URL? = nil) {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.fileURL = fileURL ?? base.appendingPathComponent("playlists.json")
        load()
    }

    func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        playlists = (try? JSONDecoder.bemo.decode([Playlist].self, from: data)) ?? []
    }

    func save() {
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if let data = try? JSONEncoder.bemo.encode(playlists) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    @discardableResult
    func create(name: String, trackIDs: [String] = []) -> Playlist {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let playlist = Playlist(name: trimmed.isEmpty ? "Playlist" : trimmed, trackIDs: trackIDs)
        playlists.append(playlist)
        save()
        return playlist
    }

    func rename(_ playlist: Playlist, to name: String) {
        guard let index = playlists.firstIndex(where: { $0.id == playlist.id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        playlists[index].name = trimmed
        playlists[index].updatedAt = Date()
        save()
    }

    func delete(_ playlist: Playlist) {
        playlists.removeAll { $0.id == playlist.id }
        save()
    }

    /// Returns false when the track was already in the playlist.
    @discardableResult
    func add(trackID: String, to playlist: Playlist) -> Bool {
        guard let index = playlists.firstIndex(where: { $0.id == playlist.id }) else { return false }
        guard !playlists[index].trackIDs.contains(trackID) else { return false }
        playlists[index].trackIDs.append(trackID)
        playlists[index].updatedAt = Date()
        save()
        return true
    }

    func remove(trackID: String, from playlist: Playlist) {
        guard let index = playlists.firstIndex(where: { $0.id == playlist.id }) else { return }
        playlists[index].trackIDs.removeAll { $0 == trackID }
        playlists[index].updatedAt = Date()
        save()
    }

    func replaceAll(_ newPlaylists: [Playlist]) {
        playlists = newPlaylists
        save()
    }

    func playlist(id: String) -> Playlist? {
        playlists.first { $0.id == id }
    }
}
