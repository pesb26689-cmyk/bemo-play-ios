import Foundation

/// Writes small, real PCM WAV files. Used by the UI-test launch hook and by the
/// unit tests so scanning, metadata fallback and playback are exercised against
/// actual audio rather than mock objects.
enum TestAudioFactory {
    struct Spec {
        var fileName: String
        var seconds: Double
        var frequency: Double
        var sampleRate: Int = 44100
    }

    @discardableResult
    static func write(_ spec: Spec, to directory: URL) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(spec.fileName)
        let channels = 1
        let frameCount = Int(spec.seconds * Double(spec.sampleRate))
        let bitsPerSample = 16
        let byteRate = spec.sampleRate * channels * bitsPerSample / 8
        let blockAlign = channels * bitsPerSample / 8
        let dataSize = frameCount * blockAlign

        var data = Data()
        func append(_ value: UInt32) { var v = value.littleEndian; withUnsafeBytes(of: &v) { data.append(contentsOf: $0) } }
        func append(_ value: UInt16) { var v = value.littleEndian; withUnsafeBytes(of: &v) { data.append(contentsOf: $0) } }
        func append(_ string: String) { data.append(contentsOf: Array(string.utf8)) }

        append("RIFF"); append(UInt32(36 + dataSize)); append("WAVE")
        append("fmt "); append(UInt32(16)); append(UInt16(1)); append(UInt16(channels))
        append(UInt32(spec.sampleRate)); append(UInt32(byteRate))
        append(UInt16(blockAlign)); append(UInt16(bitsPerSample))
        append("data"); append(UInt32(dataSize))

        var samples = Data(capacity: dataSize)
        for frame in 0..<frameCount {
            let t = Double(frame) / Double(spec.sampleRate)
            // Gentle fade in/out keeps the tone from clicking at the boundaries.
            let envelope = min(1.0, min(t * 8, (spec.seconds - t) * 8))
            let value = sin(2 * Double.pi * spec.frequency * t) * 0.25 * max(0, envelope)
            var sample = Int16(value * Double(Int16.max)).littleEndian
            withUnsafeBytes(of: &sample) { samples.append(contentsOf: $0) }
        }
        data.append(samples)
        try data.write(to: url)
        return url
    }

    /// The fixture set the UI tests seed into the library.
    static func seedDefaultLibrary(in directory: URL) throws {
        let specs: [Spec] = [
            .init(fileName: "Nour - Morning Light.wav", seconds: 26, frequency: 440),
            .init(fileName: "Nour - Desert Wind.wav", seconds: 18, frequency: 523.25),
            .init(fileName: "Kareem - Night Drive.wav", seconds: 32, frequency: 349.23),
            .init(fileName: "Kareem - Silver Line.wav", seconds: 20, frequency: 392)
        ]
        for spec in specs { try write(spec, to: directory) }
        // Nested folders so the Folders tab has something to browse, plus a second
        // copy of Morning Light in another folder so the duplicate finder has a real
        // match to report.
        try write(
            .init(fileName: "Kareem - Live Intro.wav", seconds: 12, frequency: 261.63),
            to: directory.appendingPathComponent("Archive", isDirectory: true)
        )
        try write(
            .init(fileName: "Kareem - Live Intro.wav", seconds: 12, frequency: 261.63),
            to: directory.appendingPathComponent("Live Set", isDirectory: true)
        )
        // A real .lrc sidecar so the lyrics screen is exercised with synced lyrics.
        let lrc = """
        [ti:Morning Light]
        [ar:Nour]
        [00:00.20]Morning light upon the wall
        [00:02.00]A quiet room, a distant call
        [00:04.00]بيمو بلاي يشغّل الأغاني
        [00:05.50]كل حاجة على الجهاز
        """
        let lrcURL = directory.appendingPathComponent("Nour - Morning Light.lrc")
        try lrc.write(to: lrcURL, atomically: true, encoding: .utf8)
    }
}
