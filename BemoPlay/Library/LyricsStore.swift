import AVFoundation
import Foundation

/// Lyrics come from three places, in this order: a `.lrc` the user edited inside
/// the app, a `.lrc` sitting next to the audio file, then lyrics embedded in the
/// file's tags.
@MainActor
final class LyricsStore: ObservableObject {
    @Published private(set) var cache: [String: Lyrics] = [:]

    private let editedDirectory: URL

    init(directory: URL? = nil) {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.editedDirectory = directory ?? support.appendingPathComponent("Lyrics", isDirectory: true)
        try? FileManager.default.createDirectory(at: editedDirectory, withIntermediateDirectories: true)
    }

    func lyrics(for track: Track, fileURL: URL) async -> Lyrics {
        if let cached = cache[track.id] { return cached }

        if let edited = try? String(contentsOf: editedURL(for: track), encoding: .utf8), !edited.isEmpty {
            let lyrics = LRCParser.parse(edited)
            cache[track.id] = lyrics
            return lyrics
        }

        let sidecar = fileURL.deletingPathExtension().appendingPathExtension("lrc")
        if let text = try? String(contentsOf: sidecar, encoding: .utf8), !text.isEmpty {
            let lyrics = LRCParser.parse(text)
            cache[track.id] = lyrics
            return lyrics
        }

        if let embedded = await MetadataReader.lyricsText(url: fileURL), !embedded.isEmpty {
            let lyrics = LRCParser.parse(embedded)
            cache[track.id] = lyrics
            return lyrics
        }

        return .empty
    }

    func save(text: String, for track: Track) throws {
        let lyrics = LRCParser.parse(text)
        try FileManager.default.createDirectory(at: editedDirectory, withIntermediateDirectories: true)
        let body = lyrics.isSynced ? LRCParser.serialise(lyrics) : text
        try body.write(to: editedURL(for: track), atomically: true, encoding: .utf8)
        cache[track.id] = lyrics
    }

    func removeLyrics(for track: Track) {
        try? FileManager.default.removeItem(at: editedURL(for: track))
        cache[track.id] = nil
    }

    func hasLyrics(for track: Track, fileURL: URL) async -> Bool {
        !(await lyrics(for: track, fileURL: fileURL)).isEmpty
    }

    private func editedURL(for track: Track) -> URL {
        editedDirectory.appendingPathComponent("\(track.id).lrc")
    }
}
