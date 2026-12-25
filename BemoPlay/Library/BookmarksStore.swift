import Foundation

/// Saved playback positions ("audio bookmarks"), stored as one JSON file in the
/// app's support directory. Everything is local, like the rest of the app.
@MainActor
final class BookmarksStore: ObservableObject {
    @Published private(set) var bookmarks: [AudioBookmark] = []

    private let fileURL: URL

    init(fileURL: URL? = nil) {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.fileURL = fileURL ?? base.appendingPathComponent("bookmarks.json")
        load()
    }

    func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        bookmarks = (try? JSONDecoder.bemo.decode([AudioBookmark].self, from: data)) ?? []
    }

    func save() {
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if let data = try? JSONEncoder.bemo.encode(bookmarks) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    @discardableResult
    func add(trackID: String, label: String, position: Double) -> AudioBookmark {
        let bookmark = AudioBookmark(trackID: trackID, label: label, position: position)
        bookmarks.append(bookmark)
        save()
        return bookmark
    }

    func remove(_ bookmark: AudioBookmark) {
        bookmarks.removeAll { $0.id == bookmark.id }
        save()
    }

    func removeAll(trackID: String) {
        guard bookmarks.contains(where: { $0.trackID == trackID }) else { return }
        bookmarks.removeAll { $0.trackID == trackID }
        save()
    }

    /// The bookmarks of one track, in track order.
    func forTrack(_ trackID: String) -> [AudioBookmark] {
        bookmarks.filter { $0.trackID == trackID }.sorted { $0.position < $1.position }
    }

    /// One entry per track that has bookmarks, most recently saved first.
    func groups() -> [BookmarkGroup] {
        Dictionary(grouping: bookmarks) { $0.trackID }
            .map { trackID, list in
                BookmarkGroup(
                    trackID: trackID,
                    bookmarks: list.sorted { $0.createdAt > $1.createdAt }
                )
            }
            .sorted { lhs, rhs in
                let left = lhs.bookmarks.first?.createdAt ?? .distantPast
                let right = rhs.bookmarks.first?.createdAt ?? .distantPast
                return left > right
            }
    }

    func replaceAll(_ list: [AudioBookmark]) {
        bookmarks = list
        save()
    }
}
