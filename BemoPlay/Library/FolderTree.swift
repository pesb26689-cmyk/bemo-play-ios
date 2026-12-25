import Foundation

/// A folder of the music library, built from the tracks' relative paths.
struct LibraryFolder: Identifiable, Hashable {
    var id: String { path }
    /// "" for the library root, "Archive", "Archive/1999"…
    let path: String
    let name: String
    var folders: [LibraryFolder]
    var tracks: [Track]

    /// Songs in this folder only.
    var songCount: Int { tracks.count }
    /// Songs in this folder and everything below it.
    var totalSongCount: Int { tracks.count + folders.reduce(0) { $0 + $1.totalSongCount } }
}

/// Turns the flat track list into the folder tree the Folders tab shows.
enum FolderTree {
    static func build(from tracks: [Track]) -> [LibraryFolder] {
        node(at: "", name: "", tracks: tracks).folders
    }

    static func node(at path: String, name: String, tracks: [Track]) -> LibraryFolder {
        let prefix = path.isEmpty ? "" : path + "/"
        var direct: [Track] = []
        var children: [String: [Track]] = [:]

        for track in tracks {
            let relative = track.relativePath
            guard relative.hasPrefix(prefix) else { continue }
            let rest = String(relative.dropFirst(prefix.count))
            guard let slash = rest.firstIndex(of: "/") else {
                direct.append(track)
                continue
            }
            let folder = String(rest[rest.startIndex..<slash])
            guard !folder.isEmpty else {
                direct.append(track)
                continue
            }
            children[folder, default: []].append(track)
        }

        let subfolders = children.keys
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
            .map { child in
                node(at: prefix + child, name: child, tracks: children[child] ?? [])
            }

        let ordered = direct.sorted { lhs, rhs in
            if lhs.title.localizedCaseInsensitiveCompare(rhs.title) != .orderedSame {
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            return lhs.relativePath < rhs.relativePath
        }

        return LibraryFolder(path: path, name: name, folders: subfolders, tracks: ordered)
    }
}
