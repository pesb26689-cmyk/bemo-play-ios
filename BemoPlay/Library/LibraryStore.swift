import Foundation

/// Edits the user made to a track's displayed information. Stored in the app, keyed
/// by the track's path, and re-applied whenever the library is scanned.
struct TrackOverride: Codable, Hashable {
    var title: String?
    var artist: String?
    var album: String?
    var albumArtist: String?
    var genre: String?

    var isEmpty: Bool {
        [title, artist, album, albumArtist, genre].allSatisfy { ($0 ?? "").isEmpty }
    }
}

struct ImportSummary {
    var added: Int = 0
    var failed: Int = 0
    var unsupported: Int = 0
}

/// The local library: the music folder inside the app's Documents directory,
/// an index on disk, favourites and artwork files.
@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var tracks: [Track] = []
    @Published private(set) var isScanning = false
    @Published private(set) var hasLoaded = false
    @Published var favorites: Set<String> = []
    @Published private(set) var overrides: [String: TrackOverride] = [:]

    let root: URL
    private let indexURL: URL
    private let favoritesURL: URL
    private let overridesURL: URL
    private let artworkDirectory: URL
    private var artworkCache: [String: Data] = [:]

    init(root: URL? = nil, supportDirectory: URL? = nil) {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let musicRoot = root ?? documents.appendingPathComponent("Music", isDirectory: true)
        let support = supportDirectory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        self.root = musicRoot
        self.indexURL = support.appendingPathComponent("library.json")
        self.favoritesURL = support.appendingPathComponent("favorites.json")
        self.overridesURL = support.appendingPathComponent("overrides.json")
        self.artworkDirectory = caches.appendingPathComponent("Artwork", isDirectory: true)
        try? FileManager.default.createDirectory(at: musicRoot, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: artworkDirectory, withIntermediateDirectories: true)
        loadIndex()
        loadFavorites()
        loadOverrides()
    }

    // MARK: - Persistence

    private func loadIndex() {
        guard let data = try? Data(contentsOf: indexURL) else { return }
        tracks = (try? JSONDecoder.bemo.decode([Track].self, from: data)) ?? []
    }

    private func saveIndex() {
        try? FileManager.default.createDirectory(
            at: indexURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if let data = try? JSONEncoder.bemo.encode(tracks) {
            try? data.write(to: indexURL, options: .atomic)
        }
    }

    private func loadFavorites() {
        guard let data = try? Data(contentsOf: favoritesURL) else { return }
        if let stored = try? JSONDecoder.bemo.decode([String].self, from: data) {
            favorites = Set(stored)
        }
    }

    private func saveFavorites() {
        if let data = try? JSONEncoder.bemo.encode(Array(favorites)) {
            try? data.write(to: favoritesURL, options: .atomic)
        }
    }

    private func loadOverrides() {
        guard let data = try? Data(contentsOf: overridesURL) else { return }
        overrides = (try? JSONDecoder.bemo.decode([String: TrackOverride].self, from: data)) ?? [:]
    }

    private func saveOverrides() {
        if let data = try? JSONEncoder.bemo.encode(overrides) {
            try? data.write(to: overridesURL, options: .atomic)
        }
    }

    /// The edit stored for this track, if any.
    func override(for track: Track) -> TrackOverride? { overrides[track.id] }

    /// Saves an edit and rebuilds the track from the file plus the stored edit, so
    /// clearing a field really goes back to what the file itself says.
    func saveOverride(_ override: TrackOverride, for track: Track) async {
        if override.isEmpty {
            overrides.removeValue(forKey: track.id)
        } else {
            overrides[track.id] = override
        }
        saveOverrides()

        guard let index = tracks.firstIndex(where: { $0.id == track.id }) else { return }
        var rebuilt = await makeTrack(url: url(for: track), relativePath: track.relativePath)
        rebuilt.dateAdded = tracks[index].dateAdded
        tracks[index] = rebuilt
        tracks = sorted(tracks)
        saveIndex()
    }

    static func applying(_ override: TrackOverride, to track: Track) -> Track {
        var copy = track
        if let title = override.title, !title.isEmpty { copy.title = title }
        if let artist = override.artist, !artist.isEmpty { copy.artist = artist }
        if let album = override.album { copy.album = album }
        if let albumArtist = override.albumArtist, !albumArtist.isEmpty { copy.albumArtist = albumArtist }
        if let genre = override.genre { copy.genre = genre }
        return copy
    }

    func toggleFavorite(_ track: Track) {
        if favorites.contains(track.id) {
            favorites.remove(track.id)
        } else {
            favorites.insert(track.id)
        }
        saveFavorites()
    }

    func isFavorite(_ track: Track) -> Bool { favorites.contains(track.id) }

    // MARK: - Scanning

    func scan() async {
        isScanning = true
        defer {
            isScanning = false
            hasLoaded = true
        }
        let previous = Dictionary(uniqueKeysWithValues: tracks.map { ($0.relativePath, $0) })
        let files = audioFiles()
        var result: [Track] = []

        for url in files {
            let relative = relativePath(for: url)
            let size = fileSize(url)
            if let cached = previous[relative], cached.fileSize == size, FileManager.default.fileExists(atPath: url.path) {
                result.append(cached)
                continue
            }
            let track = await makeTrack(url: url, relativePath: relative)
            result.append(track)
        }

        tracks = sorted(result)
        saveIndex()
        // Drop favourites and artwork that no longer exist.
        let ids = Set(tracks.map { $0.id })
        favorites = favorites.filter { ids.contains($0) }
        saveFavorites()
    }

    func audioFiles() -> [URL] {
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]
        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return [] }
        var files: [URL] = []
        for case let url as URL in enumerator where MetadataReader.isSupported(url) {
            files.append(url)
        }
        return files.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    private func makeTrack(url: URL, relativePath: String) async -> Track {
        let meta = await MetadataReader.read(url: url)
        let parsed = FileNameParser.parse(url.lastPathComponent)
        let fallbackTitle = parsed.title.isEmpty ? url.deletingPathExtension().lastPathComponent : parsed.title
        let title = meta.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? fallbackTitle : meta.title
        let artist = meta.artist.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? parsed.artist : meta.artist
        let album = meta.album.trimmingCharacters(in: .whitespacesAndNewlines)
        let id = LibraryStore.identifier(for: relativePath)
        var hasArtwork = false
        if let artwork = meta.artwork, !artwork.isEmpty {
            hasArtwork = storeArtwork(artwork, id: id)
        } else if let existing = try? Data(contentsOf: artworkURL(for: id)), !existing.isEmpty {
            hasArtwork = true
        }
        let built = Track(
            id: id,
            relativePath: relativePath,
            title: title,
            artist: artist,
            album: album,
            albumArtist: meta.albumArtist.isEmpty ? artist : meta.albumArtist,
            genre: meta.genre,
            trackNumber: meta.trackNumber > 0 ? meta.trackNumber : parsed.trackNumber,
            discNumber: meta.discNumber,
            year: meta.year,
            duration: meta.duration,
            fileFormat: url.pathExtension.uppercased(),
            sampleRate: meta.sampleRate,
            bitrate: meta.bitrate,
            fileSize: fileSize(url),
            dateAdded: Date(),
            hasArtwork: hasArtwork,
            lyricsSource: .none
        )
        guard let override = overrides[id] else { return built }
        return LibraryStore.applying(override, to: built)
    }

    private func sorted(_ list: [Track]) -> [Track] {
        list.sorted { lhs, rhs in
            if lhs.artist.localizedCaseInsensitiveCompare(rhs.artist) != .orderedSame {
                return lhs.artist.localizedCaseInsensitiveCompare(rhs.artist) == .orderedAscending
            }
            if lhs.album.localizedCaseInsensitiveCompare(rhs.album) != .orderedSame {
                return lhs.album.localizedCaseInsensitiveCompare(rhs.album) == .orderedAscending
            }
            return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }
    }

    // MARK: - Import

    func importFiles(_ urls: [URL]) async -> ImportSummary {
        var summary = ImportSummary()
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                if url.hasDirectoryPath {
                    let copied = try copyDirectory(url)
                    summary.added += copied.added
                    summary.failed += copied.failed
                    summary.unsupported += copied.unsupported
                } else if MetadataReader.isSupported(url) {
                    _ = try copyIntoLibrary(url, subfolder: nil)
                    summary.added += 1
                } else {
                    summary.unsupported += 1
                }
            } catch {
                summary.failed += 1
            }
        }
        if summary.added > 0 {
            await scan()
        }
        return summary
    }

    private func copyDirectory(_ directory: URL) throws -> ImportSummary {
        var summary = ImportSummary()
        let keys: [URLResourceKey] = [.isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(
            at: directory,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else { return summary }
        let folderName = directory.lastPathComponent
        for case let file as URL in enumerator {
            if MetadataReader.isSupported(file) {
                do {
                    _ = try copyIntoLibrary(file, subfolder: folderName)
                    summary.added += 1
                } catch {
                    summary.failed += 1
                }
            } else if (try? file.resourceValues(forKeys: Set(keys)).isRegularFile) == true {
                summary.unsupported += 1
            }
        }
        return summary
    }

    @discardableResult
    private func copyIntoLibrary(_ url: URL, subfolder: String?) throws -> URL {
        var directory = root
        if let subfolder {
            directory = root.appendingPathComponent(sanitise(subfolder), isDirectory: true)
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var destination = directory.appendingPathComponent(url.lastPathComponent)
        var counter = 2
        while FileManager.default.fileExists(atPath: destination.path) {
            let stem = url.deletingPathExtension().lastPathComponent
            let ext = url.pathExtension
            destination = directory.appendingPathComponent("\(stem) (\(counter)).\(ext)")
            counter += 1
        }
        try FileManager.default.copyItem(at: url, to: destination)
        return destination
    }

    func addTrackFromInbox(_ url: URL) async -> Bool {
        guard MetadataReader.isSupported(url) else { return false }
        do {
            _ = try copyIntoLibrary(url, subfolder: nil)
            await scan()
            return true
        } catch {
            return false
        }
    }

    func delete(_ track: Track) {
        let url = url(for: track)
        try? FileManager.default.removeItem(at: url)
        try? FileManager.default.removeItem(at: artworkURL(for: track.id))
        tracks.removeAll { $0.id == track.id }
        favorites.remove(track.id)
        saveFavorites()
        saveIndex()
    }

    // MARK: - Lookups

    func track(id: String) -> Track? { tracks.first { $0.id == id } }

    func tracks(ids: [String]) -> [Track] {
        ids.compactMap { track(id: $0) }
    }

    func url(for track: Track) -> URL {
        root.appendingPathComponent(track.relativePath)
    }

    var favoriteTracks: [Track] { tracks.filter { favorites.contains($0.id) } }

    var albums: [Album] {
        let grouped = Dictionary(grouping: tracks) { "\($0.albumArtist.isEmpty ? $0.artist : $0.albumArtist)|\($0.displayAlbum)" }
        return grouped.values.compactMap { list -> Album? in
            guard let first = list.first else { return nil }
            let ordered = list.sorted {
                if $0.discNumber != $1.discNumber { return $0.discNumber < $1.discNumber }
                return $0.trackNumber < $1.trackNumber
            }
            return Album(title: first.displayAlbum, albumArtist: first.albumArtist.isEmpty ? first.displayArtist : first.albumArtist, tracks: ordered)
        }
        .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    var artists: [Artist] {
        let grouped = Dictionary(grouping: tracks) { $0.displayArtist }
        return grouped.map { name, list in
            let albumGroups = Dictionary(grouping: list) { $0.displayAlbum }
            let albums = albumGroups.map { title, tracks -> Album in
                Album(title: title, albumArtist: name, tracks: tracks.sorted { $0.trackNumber < $1.trackNumber })
            }
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
            return Artist(name: name, tracks: list, albums: albums)
        }
        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var genres: [Genre] {
        let grouped = Dictionary(grouping: tracks) { $0.genre.isEmpty ? Track.unknownGenre : $0.genre }
        return grouped.map { Genre(name: $0.key, tracks: $0.value) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var totalDuration: Double { tracks.reduce(0) { $0 + $1.duration } }
    var totalSize: Int64 { tracks.reduce(0) { $0 + $1.fileSize } }

    // MARK: - Artwork

    func artworkData(for track: Track) -> Data? {
        if let cached = artworkCache[track.id] { return cached }
        guard let data = try? Data(contentsOf: artworkURL(for: track.id)) else { return nil }
        artworkCache[track.id] = data
        return data
    }

    func artworkData(for album: Album) -> Data? {
        if let track = album.artworkTrack { return artworkData(for: track) }
        return nil
    }

    private func artworkURL(for id: String) -> URL {
        artworkDirectory.appendingPathComponent("\(id).art")
    }

    private func storeArtwork(_ data: Data, id: String) -> Bool {
        do {
            try data.write(to: artworkURL(for: id), options: .atomic)
            artworkCache[id] = data
            return true
        } catch {
            return false
        }
    }

    // MARK: - Helpers

    private func relativePath(for url: URL) -> String {
        let base = root.standardizedFileURL.path
        let full = url.standardizedFileURL.path
        guard full.hasPrefix(base) else { return url.lastPathComponent }
        var relative = String(full.dropFirst(base.count))
        if relative.hasPrefix("/") { relative.removeFirst() }
        return relative
    }

    private func fileSize(_ url: URL) -> Int64 {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        return Int64(values?.fileSize ?? 0)
    }

    private func sanitise(_ name: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\:*?\"<>|")
        let cleaned = name.components(separatedBy: invalid).joined(separator: "-")
        return cleaned.isEmpty ? "Imported" : cleaned
    }

    nonisolated static func identifier(for relativePath: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in relativePath.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return String(format: "%016llx", hash)
    }
}
