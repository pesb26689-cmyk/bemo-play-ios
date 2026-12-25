import Foundation

/// Pure playback-order logic: shuffle, repeat, next/previous. No audio, no UI,
/// so the behaviour is covered by unit tests.
struct PlaybackQueue: Equatable {
    private(set) var trackIDs: [String]
    private(set) var sourceOrder: [String]
    private(set) var index: Int
    var repeatMode: RepeatMode
    private(set) var shuffled: Bool

    init(trackIDs: [String], startAt: Int = 0, shuffled: Bool = false, repeatMode: RepeatMode = .off, seed: UInt64 = 0x2545F4914F6CDD1D) {
        self.sourceOrder = trackIDs
        self.repeatMode = repeatMode
        self.shuffled = false
        self.trackIDs = trackIDs
        self.index = trackIDs.isEmpty ? 0 : min(max(0, startAt), trackIDs.count - 1)
        if shuffled {
            setShuffled(true, seed: seed)
        }
    }

    var isEmpty: Bool { trackIDs.isEmpty }

    var currentTrackID: String? {
        guard trackIDs.indices.contains(index) else { return nil }
        return trackIDs[index]
    }

    var upcoming: [String] {
        guard !trackIDs.isEmpty else { return [] }
        let start = min(index + 1, trackIDs.count)
        return Array(trackIDs[start...])
    }

    var previousTrackIDs: [String] {
        guard index > 0 else { return [] }
        return Array(trackIDs[0..<index])
    }

    mutating func setShuffled(_ on: Bool, seed: UInt64 = 0x2545F4914F6CDD1D) {
        guard on != shuffled else { return }
        let current = currentTrackID
        if on {
            var generator = SeededGenerator(seed: seed)
            var rest = sourceOrder
            if let current, let position = rest.firstIndex(of: current) {
                rest.remove(at: position)
                rest.shuffle(using: &generator)
                rest.insert(current, at: 0)
                trackIDs = rest
                index = 0
            } else {
                rest.shuffle(using: &generator)
                trackIDs = rest
                index = 0
            }
        } else {
            trackIDs = sourceOrder
            if let current, let position = sourceOrder.firstIndex(of: current) {
                index = position
            } else {
                index = 0
            }
        }
        shuffled = on
    }

    /// Advances the queue. `automatic` is true when a track ended on its own, which is
    /// when "repeat one" replays the same track instead of moving on.
    mutating func advance(automatic: Bool) -> String? {
        guard !trackIDs.isEmpty else { return nil }
        if automatic, repeatMode == .one {
            return currentTrackID
        }
        if index + 1 < trackIDs.count {
            index += 1
            return currentTrackID
        }
        if repeatMode == .all {
            index = 0
            return currentTrackID
        }
        return nil
    }

    /// True when `advance` would run past the end with repeat off.
    func isAtEnd() -> Bool {
        guard !trackIDs.isEmpty else { return true }
        return index + 1 >= trackIDs.count && repeatMode != .all
    }

    mutating func goBack() -> String? {
        guard !trackIDs.isEmpty else { return nil }
        if index > 0 {
            index -= 1
            return currentTrackID
        }
        if repeatMode == .all {
            index = trackIDs.count - 1
            return currentTrackID
        }
        return currentTrackID
    }

    mutating func jump(to trackID: String) -> Bool {
        guard let position = trackIDs.firstIndex(of: trackID) else { return false }
        index = position
        return true
    }

    mutating func insertNext(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        let insertAt = min(index + 1, trackIDs.count)
        trackIDs.insert(contentsOf: ids, at: insertAt)
        for id in ids where !sourceOrder.contains(id) {
            sourceOrder.append(id)
        }
    }

    mutating func append(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        trackIDs.append(contentsOf: ids)
        for id in ids where !sourceOrder.contains(id) {
            sourceOrder.append(id)
        }
    }

    mutating func removeUpcoming() {
        guard !trackIDs.isEmpty else { return }
        trackIDs = Array(trackIDs.prefix(index + 1))
        sourceOrder = sourceOrder.filter { trackIDs.contains($0) }
    }
}

/// Deterministic generator so shuffled order is reproducible in tests.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}
