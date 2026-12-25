import Foundation

/// Parser for the `.lrc` lyric format.
///
/// Supports `[mm:ss.xx]`, `[mm:ss:xx]` and `[hh:mm:ss.xx]` timestamps, several
/// timestamps on one line, the `[offset:+/-ms]` tag, and plain text files that
/// carry no timestamps at all (they come back as unsynced lyrics).
enum LRCParser {
    private static let timeTag = try! NSRegularExpression(
        pattern: "\\[(\\d{1,2}):(\\d{1,2})(?:[:\\.](\\d{1,3}))?\\]"
    )
    private static let offsetTag = try! NSRegularExpression(
        pattern: "\\[offset:\\s*([+-]?\\d+)\\s*\\]",
        options: [.caseInsensitive]
    )

    static func parse(_ text: String) -> Lyrics {
        let raw = text.replacingOccurrences(of: "\r\n", with: "\n")
        var offsetSeconds: Double = 0
        let ns = raw as NSString
        if let match = offsetTag.firstMatch(in: raw, range: NSRange(location: 0, length: ns.length)),
           let valueRange = Range(match.range(at: 1), in: raw),
           let milliseconds = Double(raw[valueRange]) {
            offsetSeconds = milliseconds / 1000.0
        }

        var lines: [LyricLine] = []
        var sawTimestamp = false

        for rawLine in raw.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = String(rawLine)
            let full = NSRange(location: 0, length: (line as NSString).length)
            let matches = timeTag.matches(in: line, range: full)
            let body = timeTag.stringByReplacingMatches(in: line, range: full, withTemplate: "")
                .trimmingCharacters(in: .whitespaces)

            if matches.isEmpty {
                if !line.trimmingCharacters(in: .whitespaces).isEmpty,
                   !line.hasPrefix("[") {
                    lines.append(LyricLine(time: -1, text: line.trimmingCharacters(in: .whitespaces)))
                }
                continue
            }

            sawTimestamp = true
            for match in matches {
                let minuteRange = Range(match.range(at: 1), in: line)
                let secondRange = Range(match.range(at: 2), in: line)
                let fractionRange = match.range(at: 3).location == NSNotFound ? nil : Range(match.range(at: 3), in: line)

                let minutes = minuteRange.flatMap { Double(line[$0]) } ?? 0
                let seconds = secondRange.flatMap { Double(line[$0]) } ?? 0
                var fraction: Double = 0
                if let fractionRange {
                    let digits = String(line[fractionRange])
                    fraction = (Double(digits) ?? 0) / pow(10, Double(digits.count))
                }
                let time = minutes * 60 + seconds + fraction + offsetSeconds
                if !body.isEmpty {
                    lines.append(LyricLine(time: max(0, time), text: body))
                }
            }
        }

        if sawTimestamp {
            lines.sort { $0.time < $1.time }
            return Lyrics(lines: lines, isSynced: true, rawText: raw)
        }

        let plain = raw.split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        return Lyrics(
            lines: plain.enumerated().map { LyricLine(time: -1, text: $1) },
            isSynced: false,
            rawText: raw
        )
    }

    /// Serialises lyrics back to LRC text.
    static func serialise(_ lyrics: Lyrics) -> String {
        guard lyrics.isSynced else { return lyrics.rawText }
        return lyrics.lines
            .map { line -> String in
                let minutes = Int(line.time) / 60
                let seconds = Int(line.time) % 60
                let hundredths = Int((line.time - floor(line.time)) * 100)
                return String(format: "[%02d:%02d.%02d]%@", minutes, seconds, hundredths, line.text)
            }
            .joined(separator: "\n")
    }
}
