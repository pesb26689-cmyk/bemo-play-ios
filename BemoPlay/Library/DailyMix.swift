import Foundation

/// The Daily Mix: a short queue built from what this listener actually plays.
/// Tracks by the most played artists and genres come first, one seed per calendar
/// day keeps the order fresh without shuffling it again every time the app opens,
/// and a library with no history yet gets a stable daily selection instead.
enum DailyMix {
    struct Result {
        let tracks: [Track]
        let basedOnHistory: Bool
    }

    static func build(
        library: [Track],
        stats: PlaybackStats,
        limit: Int = 30,
        seed: UInt64,
        now: Date = Date()
    ) -> Result {
        guard !library.isEmpty else { return Result(tracks: [], basedOnHistory: false) }

        var artistPlays: [String: Int] = [:]
        var genrePlays: [String: Int] = [:]
        var playedTracks = 0
        for track in library {
            guard let entry = stats.tracks[track.id] else { continue }
            playedTracks += 1
            artistPlays[track.displayArtist, default: 0] += entry.playCount
            if !track.genre.isEmpty {
                genrePlays[track.genre, default: 0] += entry.playCount
            }
        }
        let basedOnHistory = playedTracks > 0

        var generator = SeededGenerator(seed: seed)
        var scored: [(track: Track, score: Double)] = library.map { track in
            var score = 0.0
            if basedOnHistory {
                score += 3 * Double(artistPlays[track.displayArtist] ?? 0)
                score += 2 * Double(genrePlays[track.genre] ?? 0)
                if let last = stats.tracks[track.id]?.lastPlayed,
                   now.timeIntervalSince(last) < 7 * 24 * 3_600 {
                    score += 4
                }
            }
            // A deterministic daily shuffle: the same day gives the same order.
            score += Double(generator.next() % 1_000) / 1_000.0 * 1.5
            return (track, score)
        }

        scored.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.track.id < rhs.track.id
        }

        let tracks = scored.prefix(max(1, limit)).map(\.track)
        return Result(tracks: Array(tracks), basedOnHistory: basedOnHistory)
    }

    /// One seed per calendar day, so the mix changes at midnight and stays put in
    /// between.
    static func daySeed(for date: Date = Date(), calendar: Calendar = .current) -> UInt64 {
        let day = calendar.startOfDay(for: date)
        return UInt64(max(1, Int(day.timeIntervalSince1970 / 86_400)))
    }
}
