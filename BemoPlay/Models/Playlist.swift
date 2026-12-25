import Foundation

struct Playlist: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var trackIDs: [String]
    var createdAt: Date
    var updatedAt: Date

    init(id: String = UUID().uuidString, name: String, trackIDs: [String] = [], createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.trackIDs = trackIDs
        self.createdAt = createdAt
        self.updatedAt = createdAt
    }
}

enum RepeatMode: String, Codable, CaseIterable {
    case off, all, one

    var next: RepeatMode {
        switch self {
        case .off: return .all
        case .all: return .one
        case .one: return .off
        }
    }

    var systemImage: String {
        switch self {
        case .off, .all: return "repeat"
        case .one: return "repeat.1"
        }
    }

    var isActive: Bool { self != .off }
}

enum LibraryTab: String, CaseIterable, Identifiable {
    case songs, albums, artists, playlists, folders, genres, favorites
    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .songs: return "library.tab.songs"
        case .albums: return "library.tab.albums"
        case .artists: return "library.tab.artists"
        case .playlists: return "library.tab.playlists"
        case .folders: return "library.tab.folders"
        case .genres: return "library.tab.genres"
        case .favorites: return "library.tab.favorites"
        }
    }
}

enum LibrarySort: String, CaseIterable, Identifiable {
    case title, artist, album, dateAdded, duration
    var id: String { rawValue }
    var titleKey: String { "sort.\(rawValue)" }
}

enum AppTab: String, CaseIterable, Identifiable {
    case home, search, library
    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .home: return "nav.home"
        case .search: return "nav.search"
        case .library: return "nav.library"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .search: return "magnifyingglass"
        case .library: return "books.vertical.fill"
        }
    }
}
