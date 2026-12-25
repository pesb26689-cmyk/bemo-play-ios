import Foundation

enum Formatters {
    /// "3:07" or "1:02:07"
    static func time(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds.rounded())
        let s = total % 60
        let m = (total / 60) % 60
        let h = total / 3600
        if h > 0 {
            return String(format: "%d:%02d:%02d", h, m, s)
        }
        return String(format: "%d:%02d", m, s)
    }

    /// "1:12:30" style long duration for totals.
    static func longDuration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let total = Int(seconds.rounded())
        let h = total / 3600
        let m = (total / 60) % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, total % 60) }
        return String(format: "%d:%02d", m, total % 60)
    }

    static func fileSize(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.allowedUnits = [.useMB, .useGB, .useKB]
        return formatter.string(fromByteCount: bytes)
    }

    static func trackCount(_ count: Int, language: String) -> String {
        if count == 1 {
            let single = L10n.t("album.song_count_one", language: language)
            if single != "album.song_count_one" { return single }
        }
        let format = L10n.t("album.song_count", language: language)
        return String(format: format, count)
    }
}
