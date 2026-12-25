import XCTest

/// Unit tests for the functions added to match the Android app: the duplicate
/// finder, the folder tree, audio bookmarks and the ten band equalizer settings.
@MainActor
final class DuplicateFinderTests: XCTestCase {
    private func track(
        _ title: String,
        artist: String = "Nour",
        duration: Double,
        fileSize: Int64 = 1_000,
        path: String
    ) -> Track {
        Track(
            id: LibraryStore.identifier(for: path),
            relativePath: path,
            title: title,
            artist: artist,
            album: "Album",
            albumArtist: artist,
            genre: "Pop",
            trackNumber: 1,
            discNumber: 1,
            year: 2024,
            duration: duration,
            fileFormat: "WAV",
            sampleRate: 44_100,
            bitrate: 0,
            fileSize: fileSize,
            dateAdded: Date(timeIntervalSince1970: 0),
            hasArtwork: false,
            lyricsSource: .none
        )
    }

    func testSameSongInTwoFoldersIsGrouped() {
        let tracks = [
            track("Morning Light", duration: 26, path: "Nour - Morning Light.wav"),
            track("Morning Light", duration: 26.4, path: "Archive/Nour - Morning Light.wav"),
            track("Desert Wind", duration: 18, path: "Nour - Desert Wind.wav")
        ]
        let groups = DuplicateFinder.groups(in: tracks)
        XCTAssertEqual(groups.count, 1)
        XCTAssertEqual(groups.first?.title, "Morning Light")
        XCTAssertEqual(groups.first?.tracks.count, 2)
    }

    func testLongerLiveVersionStaysApart() {
        let tracks = [
            track("Night Drive", duration: 32, path: "a/Night Drive.wav"),
            track("Night Drive", duration: 32.5, path: "b/Night Drive.wav"),
            track("Night Drive", duration: 400, path: "c/Night Drive (live).wav")
        ]
        let groups = DuplicateFinder.groups(in: tracks)
        XCTAssertEqual(groups.count, 1, "only the two short copies are duplicates")
        XCTAssertEqual(groups.first?.tracks.count, 2)
    }

    func testDifferentArtistIsNotADuplicate() {
        let tracks = [
            track("Night Drive", artist: "Kareem", duration: 32, path: "a.wav"),
            track("Night Drive", artist: "Someone", duration: 32, path: "b.wav")
        ]
        XCTAssertTrue(DuplicateFinder.groups(in: tracks).isEmpty)
    }

    func testNormalizationIgnoresCaseAndExtraSpaces() {
        let tracks = [
            track("Morning  Light", duration: 26, path: "a.wav"),
            track(" morning light ", duration: 26, path: "b.wav")
        ]
        XCTAssertEqual(DuplicateFinder.groups(in: tracks).count, 1)
    }

    func testKeeperIsTheLargestFile() {
        let tracks = [
            track("Morning Light", duration: 26, fileSize: 900, path: "small.wav"),
            track("Morning Light", duration: 26, fileSize: 4_000, path: "big.flac")
        ]
        let group = DuplicateFinder.groups(in: tracks).first
        XCTAssertEqual(DuplicateFinder.keeper(in: group!)?.relativePath, "big.flac")
    }
}

@MainActor
final class FolderTreeTests: XCTestCase {
    private func track(_ path: String) -> Track {
        Track(
            id: LibraryStore.identifier(for: path),
            relativePath: path,
            title: (path as NSString).lastPathComponent,
            artist: "Nour",
            album: "",
            albumArtist: "Nour",
            genre: "",
            trackNumber: 1,
            discNumber: 1,
            year: 0,
            duration: 20,
            fileFormat: "WAV",
            sampleRate: 44_100,
            bitrate: 0,
            fileSize: 10,
            dateAdded: Date(timeIntervalSince1970: 0),
            hasArtwork: false,
            lyricsSource: .none
        )
    }

    func testFoldersFollowTheFilesystem() {
        let tracks = [
            track("root.wav"),
            track("Archive/one.wav"),
            track("Archive/1999/two.wav"),
            track("Live Set/three.wav")
        ]
        let folders = FolderTree.build(from: tracks)
        XCTAssertEqual(folders.map(\.name), ["Archive", "Live Set"])

        let archive = folders[0]
        XCTAssertEqual(archive.tracks.count, 1)
        XCTAssertEqual(archive.folders.map(\.name), ["1999"])
        XCTAssertEqual(archive.totalSongCount, 2, "the count includes nested folders")
        XCTAssertEqual(folders[1].totalSongCount, 1)
    }

    func testEmptyLibraryHasNoFolders() {
        XCTAssertTrue(FolderTree.build(from: []).isEmpty)
    }
}

@MainActor
final class BookmarksStoreTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testBookmarksSurviveAReload() {
        let file = directory.appendingPathComponent("bookmarks.json")
        let store = BookmarksStore(fileURL: file)
        store.add(trackID: "track-a", label: "0:15", position: 15)
        store.add(trackID: "track-a", label: "1:02", position: 62)
        store.add(trackID: "track-b", label: "0:05", position: 5)

        let reloaded = BookmarksStore(fileURL: file)
        XCTAssertEqual(reloaded.bookmarks.count, 3)
        XCTAssertEqual(reloaded.forTrack("track-a").map(\.position), [15, 62])
        XCTAssertEqual(reloaded.groups().count, 2)
    }

    func testRemoveAndRemoveAll() {
        let file = directory.appendingPathComponent("bookmarks.json")
        let store = BookmarksStore(fileURL: file)
        let first = store.add(trackID: "track-a", label: "0:15", position: 15)
        store.add(trackID: "track-a", label: "1:02", position: 62)
        store.add(trackID: "track-b", label: "0:05", position: 5)

        store.remove(first)
        XCTAssertEqual(store.forTrack("track-a").count, 1)

        store.removeAll(trackID: "track-a")
        XCTAssertTrue(store.forTrack("track-a").isEmpty)
        XCTAssertEqual(store.bookmarks.count, 1)
        XCTAssertEqual(BookmarksStore(fileURL: file).bookmarks.count, 1, "deletions were saved")
    }

    func testPositionIsNeverNegative() {
        let store = BookmarksStore(fileURL: directory.appendingPathComponent("bookmarks.json"))
        let bookmark = store.add(trackID: "track-a", label: "0:00", position: -4)
        XCTAssertEqual(bookmark.position, 0)
    }
}

@MainActor
final class EqualizerSettingsTests: XCTestCase {
    func testTenBandsMatchTheAndroidLayout() {
        XCTAssertEqual(SettingsStore.equalizerFrequencies.count, 10)
        XCTAssertEqual(SettingsStore.equalizerFrequencies.first, 31)
        XCTAssertEqual(SettingsStore.equalizerFrequencies.last, 16_000)
    }

    func testOlderFiveBandGainsArePadded() {
        let migrated = SettingsStore.normalizedGains([1, 2, 3, 4, 5])
        XCTAssertEqual(migrated.count, 10)
        XCTAssertEqual(Array(migrated.prefix(5)), [1, 2, 3, 4, 5])
        XCTAssertEqual(Array(migrated.suffix(5)), [0, 0, 0, 0, 0])
    }

    func testEveryPresetHasOneGainPerBand() {
        for preset in EqualizerPreset.allCases {
            XCTAssertEqual(
                preset.gains.count,
                SettingsStore.equalizerFrequencies.count,
                "\(preset.rawValue) must define a gain for every band"
            )
        }
    }
}

@MainActor
final class DailyMixTests: XCTestCase {
    private func track(_ title: String, artist: String, genre: String = "Pop", path: String) -> Track {
        Track(
            id: LibraryStore.identifier(for: path),
            relativePath: path,
            title: title,
            artist: artist,
            album: "Album",
            albumArtist: artist,
            genre: genre,
            trackNumber: 1,
            discNumber: 1,
            year: 2024,
            duration: 30,
            fileFormat: "WAV",
            sampleRate: 44_100,
            bitrate: 0,
            fileSize: 1_000,
            dateAdded: Date(timeIntervalSince1970: 0),
            hasArtwork: false,
            lyricsSource: .none
        )
    }

    func testMostPlayedArtistComesFirst() {
        let kareem = track("Night Drive", artist: "Kareem", path: "kareem.wav")
        let other = track("Morning Light", artist: "Nour", path: "nour.wav")
        var stats = PlaybackStats()
        for _ in 0..<5 { stats.registerPlay(trackID: kareem.id) }

        let mix = DailyMix.build(library: [other, kareem], stats: stats, seed: 42)
        XCTAssertTrue(mix.basedOnHistory)
        XCTAssertEqual(mix.tracks.first?.id, kareem.id, "the played artist leads the mix")
    }

    func testSameSeedGivesTheSameOrder() {
        let library = (0..<12).map { track("Song \($0)", artist: "A\($0 % 3)", path: "f\($0).wav") }
        let first = DailyMix.build(library: library, stats: PlaybackStats(), seed: 7)
        let second = DailyMix.build(library: library, stats: PlaybackStats(), seed: 7)
        XCTAssertEqual(first.tracks.map(\.id), second.tracks.map(\.id))
        XCTAssertFalse(first.basedOnHistory)
    }

    func testLimitAndEmptyLibrary() {
        let library = (0..<40).map { track("Song \($0)", artist: "A", path: "g\($0).wav") }
        let mix = DailyMix.build(library: library, stats: PlaybackStats(), limit: 10, seed: 1)
        XCTAssertEqual(mix.tracks.count, 10)
        XCTAssertTrue(DailyMix.build(library: [], stats: PlaybackStats(), seed: 1).tracks.isEmpty)
    }

    func testDaySeedChangesPerDay() {
        let calendar = Calendar(identifier: .gregorian)
        let monday = Date(timeIntervalSince1970: 1_766_000_000)
        let tuesday = monday.addingTimeInterval(86_400)
        XCTAssertNotEqual(
            DailyMix.daySeed(for: monday, calendar: calendar),
            DailyMix.daySeed(for: tuesday, calendar: calendar)
        )
    }
}

@MainActor
final class ThemeStyleTests: XCTestCase {
    func testEveryStyleHasItsOwnColours() {
        XCTAssertGreaterThanOrEqual(BemoPaletteStyle.all.count, 2)
        let ids = Set(BemoPaletteStyle.all.map(\.id))
        XCTAssertEqual(ids.count, BemoPaletteStyle.all.count, "style ids are unique")
        for style in BemoPaletteStyle.all {
            XCTAssertNotEqual(style.cyan, style.magenta, "\(style.id) needs a real spectrum")
        }
    }

    func testUnknownStyleFallsBackAndApplyChangesThePalette() {
        XCTAssertEqual(BemoPaletteStyle.named("does-not-exist").id, BemoPaletteStyle.fallback.id)
        let original = BemoPalette.theme.style
        defer { BemoPalette.apply(original) }
        BemoPalette.apply(BemoPaletteStyle.named("ocean"))
        XCTAssertEqual(BemoPalette.theme.style.id, "ocean")
    }
}

@MainActor
final class TrackOverrideTests: XCTestCase {
    private func track() -> Track {
        Track(
            id: LibraryStore.identifier(for: "a.wav"),
            relativePath: "a.wav",
            title: "Night Drive",
            artist: "Kareem",
            album: "Album",
            albumArtist: "Kareem",
            genre: "Pop",
            trackNumber: 1,
            discNumber: 1,
            year: 2024,
            duration: 30,
            fileFormat: "WAV",
            sampleRate: 44_100,
            bitrate: 0,
            fileSize: 1_000,
            dateAdded: Date(timeIntervalSince1970: 0),
            hasArtwork: false,
            lyricsSource: .none
        )
    }

    func testApplyingAnOverrideReplacesOnlyTheEditedFields() {
        let edited = LibraryStore.applying(
            TrackOverride(title: "Night Drive (Edited)", artist: "Kareem Y"),
            to: track()
        )
        XCTAssertEqual(edited.title, "Night Drive (Edited)")
        XCTAssertEqual(edited.artist, "Kareem Y")
        XCTAssertEqual(edited.album, "Album")
        XCTAssertEqual(edited.relativePath, "a.wav")
    }

    func testEmptyTitleFallsBackToTheFile() {
        let edited = LibraryStore.applying(TrackOverride(title: ""), to: track())
        XCTAssertEqual(edited.title, "Night Drive")
    }

    func testEmptyOverrideIsDetected() {
        XCTAssertTrue(TrackOverride().isEmpty)
        XCTAssertTrue(TrackOverride(title: "", album: "").isEmpty)
        XCTAssertFalse(TrackOverride(genre: "Jazz").isEmpty)
    }
}
