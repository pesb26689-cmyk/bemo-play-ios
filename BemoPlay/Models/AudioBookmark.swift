import Foundation

/// One saved position inside a track, like the Android app's audio bookmarks.
struct AudioBookmark: Identifiable, Codable, Hashable {
    var id: String
    var trackID: String
    var label: String
    /// Seconds from the start of the track.
    var position: Double
    var createdAt: Date

    init(
        id: String = UUID().uuidString,
        trackID: String,
        label: String,
        position: Double,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.trackID = trackID
        self.label = label
        self.position = max(0, position)
        self.createdAt = createdAt
    }
}

/// Every bookmark of one track, newest first.
struct BookmarkGroup: Identifiable, Hashable {
    var id: String { trackID }
    let trackID: String
    let bookmarks: [AudioBookmark]
}
