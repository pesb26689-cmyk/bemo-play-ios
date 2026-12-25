import Foundation

/// Duplicate detection with the same rule as the Android app: two tracks are
/// duplicates when their normalized title and artist match and their durations are
/// within a few seconds of each other, so a studio cut and a much longer live version
/// stay apart while the same track imported twice (or in two formats) is grouped.
enum DuplicateFinder {
    static let durationTolerance: Double = 3.0

    struct Group: Identifiable, Hashable {
        var id: String { "\(DuplicateFinder.normalize(title))|\(DuplicateFinder.normalize(artist))" }
        let title: String
        let artist: String
        let tracks: [Track]
    }

    static func normalize(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\n" })
            .joined(separator: " ")
    }

    static func groups(in tracks: [Track], tolerance: Double = durationTolerance) -> [Group] {
        var result: [Group] = []
        let buckets = Dictionary(grouping: tracks) {
            "\(normalize($0.title))|\(normalize($0.displayArtist))"
        }

        for bucket in buckets.values where bucket.count > 1 {
            let sorted = bucket.sorted { $0.duration < $1.duration }
            var cluster: [Track] = [sorted[0]]
            for index in 1..<sorted.count {
                let track = sorted[index]
                if track.duration - (cluster.first?.duration ?? 0) <= tolerance {
                    cluster.append(track)
                } else {
                    append(&result, cluster)
                    cluster = [track]
                }
            }
            append(&result, cluster)
        }

        return result.sorted { lhs, rhs in
            if lhs.tracks.count != rhs.tracks.count { return lhs.tracks.count > rhs.tracks.count }
            return lhs.title.lowercased() < rhs.title.lowercased()
        }
    }

    private static func append(_ result: inout [Group], _ cluster: [Track]) {
        guard cluster.count > 1, let head = cluster.first else { return }
        result.append(Group(title: head.title, artist: head.displayArtist, tracks: cluster))
    }

    /// The copy to keep: the largest file, which is usually the highest quality one.
    static func keeper(in group: Group) -> Track? {
        group.tracks.max { $0.fileSize < $1.fileSize }
    }
}
