import Foundation

struct TrackStats: Codable, Hashable {
    var playCount: Int = 0
    var lastPlayed: Date?
    var secondsPlayed: Double = 0
}

struct PlaybackStats: Codable {
    var tracks: [String: TrackStats] = [:]
    var recentlyPlayed: [String] = []
    var totalSeconds: Double = 0

    mutating func registerPlay(trackID: String, at date: Date = Date()) {
        var entry = tracks[trackID] ?? TrackStats()
        entry.playCount += 1
        entry.lastPlayed = date
        tracks[trackID] = entry
        recentlyPlayed.removeAll { $0 == trackID }
        recentlyPlayed.insert(trackID, at: 0)
        if recentlyPlayed.count > 60 { recentlyPlayed = Array(recentlyPlayed.prefix(60)) }
    }

    mutating func addListening(trackID: String, seconds: Double) {
        guard seconds > 0 else { return }
        var entry = tracks[trackID] ?? TrackStats()
        entry.secondsPlayed += seconds
        tracks[trackID] = entry
        totalSeconds += seconds
    }
}
