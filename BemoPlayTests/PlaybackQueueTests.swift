import XCTest

final class PlaybackQueueTests: XCTestCase {
    func testNextMovesForward() {
        var queue = PlaybackQueue(trackIDs: ["a", "b", "c"], startAt: 0)
        XCTAssertEqual(queue.currentTrackID, "a")
        XCTAssertEqual(queue.advance(automatic: true), "b")
        XCTAssertEqual(queue.advance(automatic: true), "c")
        XCTAssertNil(queue.advance(automatic: true))
    }

    func testRepeatAllWraps() {
        var queue = PlaybackQueue(trackIDs: ["a", "b"], startAt: 1, repeatMode: .all)
        XCTAssertEqual(queue.advance(automatic: true), "a")
    }

    func testRepeatOneRepeatsOnlyOnAutomaticAdvance() {
        var queue = PlaybackQueue(trackIDs: ["a", "b"], startAt: 0, repeatMode: .one)
        XCTAssertEqual(queue.advance(automatic: true), "a")
        XCTAssertEqual(queue.advance(automatic: false), "b")
    }

    func testPreviousAtStartStays() {
        var queue = PlaybackQueue(trackIDs: ["a", "b"], startAt: 0)
        XCTAssertEqual(queue.goBack(), "a")
        _ = queue.advance(automatic: true)
        XCTAssertEqual(queue.goBack(), "a")
    }

    func testShuffleKeepsCurrentFirstAndIsDeterministic() {
        let ids = ["a", "b", "c", "d", "e", "f"]
        var first = PlaybackQueue(trackIDs: ids, startAt: 2, shuffled: true, seed: 42)
        var second = PlaybackQueue(trackIDs: ids, startAt: 2, shuffled: true, seed: 42)
        XCTAssertEqual(first.currentTrackID, "c")
        XCTAssertEqual(first.trackIDs, second.trackIDs)
        XCTAssertEqual(first.trackIDs.count, ids.count)
        XCTAssertEqual(Set(first.trackIDs), Set(ids))

        first.setShuffled(false)
        XCTAssertEqual(first.trackIDs, ids)
        XCTAssertEqual(first.currentTrackID, "c")

        second.setShuffled(false)
        XCTAssertEqual(second.currentTrackID, "c")
    }

    func testJumpAndUpcoming() {
        var queue = PlaybackQueue(trackIDs: ["a", "b", "c"], startAt: 0)
        XCTAssertTrue(queue.jump(to: "b"))
        XCTAssertEqual(queue.upcoming, ["c"])
        XCTAssertEqual(queue.previousTrackIDs, ["a"])
    }

    func testInsertNextAndClearUpcoming() {
        var queue = PlaybackQueue(trackIDs: ["a", "b"], startAt: 0)
        queue.insertNext(["x"])
        XCTAssertEqual(queue.trackIDs, ["a", "x", "b"])
        queue.removeUpcoming()
        XCTAssertEqual(queue.trackIDs, ["a"])
    }
}

final class LibraryStoreTests: XCTestCase {
    private var root: URL!
    private var support: URL!

    override func setUpWithError() throws {
        let base = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("bemo-tests-\(UUID().uuidString)")
        root = base.appendingPathComponent("Music")
        support = base.appendingPathComponent("Support")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root.deletingLastPathComponent())
    }

    @MainActor
    func testScanReadsRealFilesAndFallsBackToFileNames() async throws {
        try TestAudioFactory.write(.init(fileName: "Nour - Morning Light.wav", seconds: 2, frequency: 440), to: root)
        try TestAudioFactory.write(.init(fileName: "Kareem - Night Drive.wav", seconds: 1, frequency: 330), to: root)

        let library = LibraryStore(root: root, supportDirectory: support)
        await library.scan()

        XCTAssertEqual(library.tracks.count, 2)
        let titles = Set(library.tracks.map { $0.title })
        XCTAssertEqual(titles, ["Morning Light", "Night Drive"])
        let artists = Set(library.tracks.map { $0.artist })
        XCTAssertEqual(artists, ["Nour", "Kareem"])
        for track in library.tracks {
            XCTAssertGreaterThan(track.duration, 0.5, "duration must come from the real file")
            XCTAssertEqual(track.sampleRate, 44100, accuracy: 1)
            XCTAssertEqual(track.fileFormat, "WAV")
            XCTAssertFalse(track.id.isEmpty)
        }
        XCTAssertEqual(library.artists.count, 2)
        XCTAssertEqual(library.albums.count, 2)
    }

    @MainActor
    func testFavoritesAndDelete() async throws {
        try TestAudioFactory.write(.init(fileName: "Nour - Morning Light.wav", seconds: 1, frequency: 440), to: root)
        let library = LibraryStore(root: root, supportDirectory: support)
        await library.scan()
        guard let track = library.tracks.first else { return XCTFail("no track") }

        library.toggleFavorite(track)
        XCTAssertTrue(library.isFavorite(track))
        XCTAssertEqual(library.favoriteTracks.count, 1)

        library.delete(track)
        XCTAssertTrue(library.tracks.isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: library.url(for: track).path))
    }

    @MainActor
    func testImportCopiesFileIntoLibrary() async throws {
        let source = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("incoming-\(UUID().uuidString).wav")
        try TestAudioFactory.write(.init(fileName: source.lastPathComponent, seconds: 1, frequency: 440), to: source.deletingLastPathComponent())

        let library = LibraryStore(root: root, supportDirectory: support)
        let summary = await library.importFiles([source])
        XCTAssertEqual(summary.added, 1)
        XCTAssertEqual(library.tracks.count, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: library.url(for: library.tracks[0]).path))
    }

    @MainActor
    func testRejectsUnsupportedExtension() async throws {
        let source = root.appendingPathComponent("notes.txt")
        try "hello".write(to: source, atomically: true, encoding: .utf8)
        let library = LibraryStore(root: root, supportDirectory: support)
        await library.scan()
        XCTAssertTrue(library.tracks.isEmpty)
    }
}

final class PlaylistStoreTests: XCTestCase {
    @MainActor
    func testCreateAddRemoveAndReload() throws {
        let file = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("playlists-\(UUID().uuidString).json")
        let store = PlaylistStore(fileURL: file)
        let playlist = store.create(name: "Road trip", trackIDs: ["a"])
        XCTAssertEqual(store.playlists.count, 1)
        XCTAssertTrue(store.add(trackID: "b", to: playlist))
        XCTAssertFalse(store.add(trackID: "b", to: playlist), "duplicates are refused")
        store.remove(trackID: "a", from: playlist)
        XCTAssertEqual(store.playlist(id: playlist.id)?.trackIDs, ["b"])

        let reloaded = PlaylistStore(fileURL: file)
        XCTAssertEqual(reloaded.playlists.first?.name, "Road trip")
        XCTAssertEqual(reloaded.playlists.first?.trackIDs, ["b"])

        reloaded.rename(reloaded.playlists[0], to: "Night")
        XCTAssertEqual(reloaded.playlists.first?.name, "Night")
        reloaded.delete(reloaded.playlists[0])
        XCTAssertTrue(reloaded.playlists.isEmpty)
    }
}

final class StatsStoreTests: XCTestCase {
    @MainActor
    func testRegisterPlayAndListening() {
        let file = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("stats-\(UUID().uuidString).json")
        let store = StatsStore(fileURL: file)
        store.registerPlay(trackID: "a")
        store.registerPlay(trackID: "a")
        store.registerPlay(trackID: "b")
        store.addListening(trackID: "a", seconds: 30)

        XCTAssertEqual(store.playCount(for: "a"), 2)
        XCTAssertEqual(store.stats.recentlyPlayed.first, "b")
        XCTAssertEqual(store.stats.totalSeconds, 30, accuracy: 0.001)
        XCTAssertEqual(store.topTracks(limit: 1).first?.trackID, "a")

        let reloaded = StatsStore(fileURL: file)
        XCTAssertEqual(reloaded.playCount(for: "a"), 2)
    }
}

final class SettingsStoreTests: XCTestCase {
    @MainActor
    func testDefaultsAndPersistence() throws {
        let suite = "bemo.settings.test.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else { return XCTFail("no suite") }
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = SettingsStore(defaults: defaults)
        XCTAssertEqual(store.language, "ar")
        XCTAssertTrue(store.isRightToLeft)
        XCTAssertTrue(store.gaplessEnabled)
        XCTAssertEqual(store.crossfadeSeconds, 0)

        store.setLanguage("en")
        store.crossfadeSeconds = 4
        store.gaplessEnabled = false
        store.applyPreset(.bass)

        let reloaded = SettingsStore(defaults: defaults)
        XCTAssertEqual(reloaded.language, "en")
        XCTAssertFalse(reloaded.isRightToLeft)
        XCTAssertEqual(reloaded.crossfadeSeconds, 4)
        XCTAssertFalse(reloaded.gaplessEnabled)
        XCTAssertEqual(reloaded.equalizerPreset, "bass")
        XCTAssertEqual(reloaded.equalizerGains, EqualizerPreset.bass.gains)
    }

    @MainActor
    func testRejectsUnsupportedLanguage() {
        let suite = "bemo.settings.test.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suite) else { return XCTFail("no suite") }
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = SettingsStore(defaults: defaults)
        store.setLanguage("fr")
        XCTAssertEqual(store.language, "ar")
    }
}

final class LocalizationTests: XCTestCase {
    /// The strings are copied into both the app and the test bundle; the first
    /// candidate that actually contains them wins.
    private var appBundle: Bundle {
        let testBundle = Bundle(for: LocalizationTests.self)
        let candidates: [URL] = [
            testBundle.bundleURL,
            testBundle.bundleURL.deletingLastPathComponent(),
            testBundle.bundleURL.deletingLastPathComponent().deletingLastPathComponent(),
            Bundle.main.bundleURL
        ]
        for url in candidates {
            if let bundle = Bundle(url: url), bundle.path(forResource: "en", ofType: "lproj") != nil {
                return bundle
            }
        }
        return testBundle
    }

    private func keys(for language: String) -> Set<String> {
        guard let path = appBundle.path(forResource: language, ofType: "lproj"),
              let bundle = Bundle(path: path),
              let stringsPath = bundle.path(forResource: "Localizable", ofType: "strings"),
              let contents = try? String(contentsOfFile: stringsPath, encoding: .utf8) else {
            return []
        }
        var result: Set<String> = []
        for line in contents.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("\""), let end = trimmed.dropFirst().firstIndex(of: "\"") else { continue }
            let key = String(trimmed[trimmed.index(after: trimmed.startIndex)..<end])
            result.insert(key)
        }
        return result
    }

    func testArabicAndEnglishCoverTheSameKeys() {
        let english = keys(for: "en")
        let arabic = keys(for: "ar")
        XCTAssertFalse(english.isEmpty, "English strings must be bundled")
        XCTAssertFalse(arabic.isEmpty, "Arabic strings must be bundled")
        XCTAssertEqual(english, arabic, "every key must exist in both languages")
        XCTAssertGreaterThan(english.count, 100)
    }

    func testNoEmptyTranslations() {
        for language in ["en", "ar"] {
            guard let path = appBundle.path(forResource: language, ofType: "lproj"),
                  let bundle = Bundle(path: path) else { return XCTFail("missing \(language) bundle") }
            for key in keys(for: language) {
                let value = bundle.localizedString(forKey: key, value: nil, table: nil)
                XCTAssertFalse(value.trimmingCharacters(in: .whitespaces).isEmpty, "\(language).\(key) is empty")
            }
        }
    }
}

final class ColorPaletteTests: XCTestCase {
    func testDominantColorOfRedImage() throws {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 32, height: 32))
        let image = renderer.image { context in
            UIColor(red: 0.9, green: 0.1, blue: 0.1, alpha: 1).setFill()
            context.fill(CGRect(x: 0, y: 0, width: 32, height: 32))
        }
        guard let data = image.pngData(), let rgb = ColorPalette.dominantColor(from: data) else {
            return XCTFail("no colour")
        }
        XCTAssertGreaterThan(rgb.red, 0.7)
        XCTAssertLessThan(rgb.green, 0.3)
        XCTAssertLessThan(rgb.blue, 0.3)
    }
}
