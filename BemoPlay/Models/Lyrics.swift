import Foundation

struct LyricLine: Identifiable, Hashable {
    let id = UUID()
    let time: Double       // seconds from the start
    let text: String
}

/// Parsed lyrics: either synced (LRC with timestamps) or plain text.
struct Lyrics: Hashable {
    var lines: [LyricLine]
    var isSynced: Bool
    var rawText: String

    var isEmpty: Bool { lines.isEmpty }

    /// Index of the line that should be highlighted at `time`, or nil before the first line.
    func activeLineIndex(at time: Double) -> Int? {
        guard isSynced, !lines.isEmpty else { return nil }
        var low = 0
        var high = lines.count - 1
        var result: Int? = nil
        while low <= high {
            let mid = (low + high) / 2
            if lines[mid].time <= time {
                result = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }
        return result
    }

    static let empty = Lyrics(lines: [], isSynced: false, rawText: "")
}
