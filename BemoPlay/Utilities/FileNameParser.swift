import Foundation

/// Fallback metadata for files that carry no tags (common for WAV and quick exports).
/// Handles "Artist - Title", "01 - Title", "01. Title" and "01 Artist - Title".
enum FileNameParser {
    struct Parsed: Equatable {
        var artist: String = ""
        var title: String = ""
        var trackNumber: Int = 0
    }

    static func parse(_ fileName: String) -> Parsed {
        var stem = (fileName as NSString).deletingPathExtension
        var result = Parsed()

        // Leading track number: "01 ", "01. ", "01 - ", "01_"
        let patterns = [
            "^\\s*(\\d{1,3})\\s*[\\.\\-_)]\\s+",
            "^\\s*(\\d{1,3})\\s+"
        ]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern),
               let match = regex.firstMatch(in: stem, range: NSRange(stem.startIndex..., in: stem)),
               let numberRange = Range(match.range(at: 1), in: stem) {
                result.trackNumber = Int(stem[numberRange]) ?? 0
                if let full = Range(match.range, in: stem) {
                    stem = String(stem[full.upperBound...])
                }
                break
            }
        }

        let separators = [" - ", " – ", " — "]
        for separator in separators {
            if let range = stem.range(of: separator) {
                let left = String(stem[stem.startIndex..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
                let right = String(stem[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                if !left.isEmpty && !right.isEmpty {
                    result.artist = left
                    result.title = right
                    return result
                }
            }
        }

        result.title = stem.trimmingCharacters(in: .whitespaces)
        return result
    }
}
