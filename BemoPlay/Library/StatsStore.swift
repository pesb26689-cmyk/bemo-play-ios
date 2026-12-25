import Foundation

/// Listening statistics and the recently played list.
@MainActor
final class StatsStore: ObservableObject {
    @Published private(set) var stats = PlaybackStats()

    private let fileURL: URL

    init(fileURL: URL? = nil) {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.fileURL = fileURL ?? base.appendingPathComponent("stats.json")
        load()
    }

    func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        stats = (try? JSONDecoder.bemo.decode(PlaybackStats.self, from: data)) ?? PlaybackStats()
    }

    func save() {
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if let data = try? JSONEncoder.bemo.encode(stats) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    func registerPlay(trackID: String) {
        stats.registerPlay(trackID: trackID)
        save()
    }

    func addListening(trackID: String, seconds: Double) {
        stats.addListening(trackID: trackID, seconds: seconds)
        save()
    }

    func playCount(for trackID: String) -> Int {
        stats.tracks[trackID]?.playCount ?? 0
    }

    func topTracks(limit: Int = 5) -> [(trackID: String, count: Int)] {
        stats.tracks
            .map { (trackID: $0.key, count: $0.value.playCount) }
            .filter { $0.count > 0 }
            .sorted { $0.count > $1.count }
            .prefix(limit)
            .map { $0 }
    }

    func replaceAll(_ newStats: PlaybackStats) {
        stats = newStats
        save()
    }

    func reset() {
        stats = PlaybackStats()
        save()
    }
}

extension JSONEncoder {
    static var bemo: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

extension JSONDecoder {
    static var bemo: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
