import Foundation

/// One audio file in the local library.
struct Track: Identifiable, Codable, Hashable {
    let id: String              // stable: sha-ish hash of the relative path
    var relativePath: String    // relative to the music root
    var title: String
    var artist: String
    var album: String
    var albumArtist: String
    var genre: String
    var trackNumber: Int
    var discNumber: Int
    var year: Int
    var duration: Double
    var fileFormat: String      // MP3, M4A, FLAC, WAV, AIFF, AAC, OGG
    var sampleRate: Double
    var bitrate: Int            // kbps, 0 when unknown
    var fileSize: Int64
    var dateAdded: Date
    var hasArtwork: Bool
    var lyricsSource: LyricsSource

    enum LyricsSource: String, Codable {
        case none, embedded, sidecar, edited
    }

    var displayArtist: String {
        artist.isEmpty ? Track.unknownArtist : artist
    }

    var displayAlbum: String {
        album.isEmpty ? Track.unknownAlbum : album
    }

    static let unknownArtist = "Unknown Artist"
    static let unknownAlbum = "Unknown Album"
    static let unknownGenre = "Unknown Genre"

    /// "16.0 kHz • 256 kbps • RAW" style technical line, matching the Android player.
    var technicalSummary: String {
        var parts: [String] = []
        if sampleRate > 0 {
            parts.append(String(format: "%.1f kHz", sampleRate / 1000.0))
        }
        if bitrate > 0 {
            parts.append("\(bitrate) kbps")
        }
        parts.append(fileFormat)
        return parts.joined(separator: " • ")
    }
}

struct Album: Identifiable, Hashable {
    var id: String { "\(albumArtist)|\(title)" }
    let title: String
    let albumArtist: String
    var tracks: [Track]

    var duration: Double { tracks.reduce(0) { $0 + $1.duration } }
    var artworkTrack: Track? { tracks.first(where: { $0.hasArtwork }) ?? tracks.first }
    var year: Int { tracks.first(where: { $0.year > 0 })?.year ?? 0 }
}

struct Artist: Identifiable, Hashable {
    var id: String { name }
    let name: String
    var tracks: [Track]
    var albums: [Album]

    var songCount: Int { tracks.count }
}

struct Genre: Identifiable, Hashable {
    var id: String { name }
    let name: String
    var tracks: [Track]
}
