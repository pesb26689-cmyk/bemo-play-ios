import AVFoundation
import Foundation

struct AudioMetadata {
    var title: String = ""
    var artist: String = ""
    var album: String = ""
    var albumArtist: String = ""
    var genre: String = ""
    var trackNumber: Int = 0
    var discNumber: Int = 0
    var year: Int = 0
    var duration: Double = 0
    var sampleRate: Double = 0
    var bitrate: Int = 0
    var artwork: Data?
}

/// Reads tags, artwork and technical facts straight from the audio file.
enum MetadataReader {
    /// Extensions AVFoundation can decode on iOS. OGG/Vorbis is not one of them,
    /// so the app does not claim it.
    static let supportedExtensions: Set<String> = [
        "mp3", "m4a", "m4b", "aac", "wav", "aif", "aiff", "flac", "caf", "alac"
    ]

    static func isSupported(_ url: URL) -> Bool {
        supportedExtensions.contains(url.pathExtension.lowercased())
    }

    static func read(url: URL) async -> AudioMetadata {
        var meta = AudioMetadata()
        let asset = AVURLAsset(url: url, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])

        // Technical facts first: AVAudioFile gives the exact sample rate and frame count.
        if let file = try? AVAudioFile(forReading: url) {
            meta.sampleRate = file.fileFormat.sampleRate
            if file.fileFormat.sampleRate > 0 {
                meta.duration = Double(file.length) / file.fileFormat.sampleRate
            }
        }

        if let duration = try? await asset.load(.duration) {
            let seconds = CMTimeGetSeconds(duration)
            if seconds.isFinite, seconds > 0 {
                meta.duration = seconds
            }
        }

        if let common = try? await asset.load(.commonMetadata) {
            for item in common {
                guard let key = item.commonKey else { continue }
                switch key {
                case .commonKeyTitle:
                    if let value = await stringValue(item), !value.isEmpty { meta.title = value }
                case .commonKeyArtist:
                    if let value = await stringValue(item), !value.isEmpty { meta.artist = value }
                case .commonKeyAlbumName:
                    if let value = await stringValue(item), !value.isEmpty { meta.album = value }
                case .commonKeyArtwork:
                    if let data = await dataValue(item) { meta.artwork = data }
                default:
                    break
                }
            }
        }

        if let all = try? await asset.load(.metadata) {
            for item in all {
                let identifier = item.identifier?.rawValue.lowercased() ?? ""
                let value = await stringValue(item)
                if identifier.contains("albumartist") {
                    if meta.albumArtist.isEmpty, let value, !value.isEmpty { meta.albumArtist = value }
                } else if identifier.contains("genre") || identifier.contains("contenttype") {
                    if meta.genre.isEmpty, let value, !value.isEmpty { meta.genre = value }
                } else if identifier.contains("tracknumber") {
                    if let value { meta.trackNumber = leadingNumber(value) }
                } else if identifier.contains("discnumber") {
                    if let value { meta.discNumber = leadingNumber(value) }
                } else if identifier.contains("year") || identifier.contains("creationdate") || identifier.contains("recordingdate") {
                    if meta.year == 0, let value { meta.year = leadingNumber(value) }
                }
            }
        }

        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        let size = (attributes?[.size] as? NSNumber)?.int64Value ?? 0
        if meta.duration > 0.5, size > 0 {
            meta.bitrate = Int((Double(size) * 8.0) / meta.duration / 1000.0)
        }
        return meta
    }

    static func lyricsText(url: URL) async -> String? {
        let asset = AVURLAsset(url: url)
        guard let all = try? await asset.load(.metadata) else { return nil }
        for item in all {
            let identifier = item.identifier?.rawValue.lowercased() ?? ""
            guard identifier.contains("lyric") else { continue }
            if let value = await stringValue(item), !value.isEmpty { return value }
        }
        return nil
    }

    private static func stringValue(_ item: AVMetadataItem) async -> String? {
        if let value = try? await item.load(.stringValue) { return value }
        return nil
    }

    private static func dataValue(_ item: AVMetadataItem) async -> Data? {
        if let value = try? await item.load(.dataValue) { return value }
        return nil
    }

    private static func leadingNumber(_ text: String) -> Int {
        let digits = text.prefix { $0.isNumber }
        return Int(digits) ?? 0
    }
}
