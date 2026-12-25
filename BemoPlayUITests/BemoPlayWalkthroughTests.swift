import XCTest

/// Drives the real app inside the iOS simulator: seeds real WAV files and a real
/// `.lrc` sidecar, then exercises playback, seeking, queue navigation, playlists,
/// lyrics, the Arabic RTL layout, the language switch and the settings screen.
final class BemoPlayWalkthroughTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: - Helpers

    private func launchApp(language: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["BEMO_UITEST_SEED"] = "1"
        app.launchEnvironment["BEMO_UITEST_SCREENSHOTS"] = "1"
        app.launchEnvironment["BEMO_UITEST_LANGUAGE"] = language
        app.launch()
        return app
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func tapAny(_ app: XCUIApplication, _ labels: [String], timeout: TimeInterval = 6) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            for label in labels {
                let button = app.buttons[label]
                if button.exists && button.isHittable {
                    button.tap()
                    return true
                }
                let cell = app.cells[label]
                if cell.exists && cell.isHittable {
                    cell.tap()
                    return true
                }
                let text = app.staticTexts[label]
                if text.exists && text.isHittable {
                    text.tap()
                    return true
                }
                let menuItem = app.menuItems[label]
                if menuItem.exists && menuItem.isHittable {
                    menuItem.tap()
                    return true
                }
            }
            Thread.sleep(forTimeInterval: 0.25)
        }
        return false
    }


    /// Taps the first element carrying this accessibility identifier, whatever its
    /// element type turns out to be.
    private func tapIdentifier(_ app: XCUIApplication, _ identifier: String, timeout: TimeInterval = 10) -> Bool {
        let element = app.descendants(matching: .any).matching(identifier: identifier).firstMatch
        guard element.waitForExistence(timeout: timeout) else { return false }
        element.tap()
        return true
    }

    private func anyLyricLineVisible(_ app: XCUIApplication) -> Bool {
        let lines = [
            "Morning light upon the wall",
            "A quiet room, a distant call",
            "بيمو بلاي يشغّل الأغاني",
            "كل حاجة على الجهاز"
        ]
        return lines.contains { app.staticTexts[$0].exists }
    }

    // MARK: - English: the whole journey

    func testEnglishJourney() {
        let app = launchApp(language: "en")
        XCTAssertTrue(app.buttons["nav.home"].waitForExistence(timeout: 30), "app launched")
        XCTAssertTrue(app.staticTexts["Hello, welcome!"].waitForExistence(timeout: 15))
        attach(app, "en-01-home")

        // Library
        app.buttons["nav.library"].tap()
        XCTAssertTrue(app.staticTexts["library.title"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["song.row.Morning Light"].firstMatch.waitForExistence(timeout: 10), "seeded songs are listed")
        attach(app, "en-02-library-songs")

        app.buttons["library.tab.albums"].tap()
        attach(app, "en-03-library-albums")
        app.buttons["library.tab.artists"].tap()
        attach(app, "en-04-library-artists")
        app.buttons["library.tab.songs"].tap()

        // Play
        app.buttons["song.row.Morning Light"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["player.title"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["player.title"].label, "Morning Light")
        attach(app, "en-05-player")

        // Tapping a song starts playback, so the clock must already be moving.
        let elapsed = app.staticTexts["player.elapsed"]
        XCTAssertTrue(elapsed.waitForExistence(timeout: 10))
        let start = elapsed.label
        Thread.sleep(forTimeInterval: 3.5)
        let playing = elapsed.label
        XCTAssertNotEqual(start, playing, "elapsed time advances while playing (was \(start))")
        attach(app, "en-06-player-playing")

        // Pause freezes the clock
        app.buttons["player.playPause"].tap()
        Thread.sleep(forTimeInterval: 1.0)
        let paused = elapsed.label
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertEqual(paused, elapsed.label, "elapsed time freezes while paused")
        attach(app, "en-07-player-paused")
        app.buttons["player.playPause"].tap()

        // Next / previous. Morning Light is the last track in the queue, so switch
        // repeat to "all" first (which also exercises the repeat control).
        app.buttons["player.repeat"].tap()
        app.buttons["player.next"].tap()
        let titleLabel = app.staticTexts["player.title"]
        expectation(for: NSPredicate(format: "label != %@", "Morning Light"), evaluatedWith: titleLabel)
        waitForExpectations(timeout: 8)
        attach(app, "en-08-player-next-track")

        // Seek to the start first: "previous" restarts the track when it has been
        // playing for more than three seconds, which is the intended behaviour.
        let slider = app.sliders["player.slider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10))
        slider.adjust(toNormalizedSliderPosition: 0)
        Thread.sleep(forTimeInterval: 0.8)
        app.buttons["player.previous"].tap()
        expectation(for: NSPredicate(format: "label == %@", "Morning Light"), evaluatedWith: titleLabel)
        waitForExpectations(timeout: 8)

        // Seek forward with the real slider
        let beforeSeek = elapsed.label
        slider.adjust(toNormalizedSliderPosition: 0.7)
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertNotEqual(elapsed.label, beforeSeek, "seeking moved the playhead")
        attach(app, "en-09-player-seeked")

        // Synced lyrics from the .lrc sidecar
        app.buttons["player.lyrics"].tap()
        XCTAssertTrue(app.buttons["lyrics.close"].waitForExistence(timeout: 10))
        // The view auto-scrolls to the line that is playing, and SwiftUI drops
        // off-screen text from the accessibility tree, so accept any lyric line.
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertTrue(anyLyricLineVisible(app), "the .lrc sidecar was parsed and shown")
        attach(app, "en-10-lyrics")
        app.buttons["lyrics.close"].tap()
        app.buttons["player.close"].tap()

        // Playlist: create it, then add a song through the song menu
        app.buttons["nav.library"].tap()
        app.buttons["library.tab.playlists"].tap()
        XCTAssertTrue(app.buttons["library.newPlaylist"].waitForExistence(timeout: 10))
        app.buttons["library.newPlaylist"].tap()
        let nameField = app.alerts.textFields.firstMatch
        XCTAssertTrue(nameField.waitForExistence(timeout: 10))
        nameField.typeText("Road Trip")
        app.alerts.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Road Trip"].waitForExistence(timeout: 10), "playlist was created")
        attach(app, "en-11-playlists")

        // The song menu is a system platter outside the app's accessibility tree:
        // record that it opens with every action, then dismiss it and add the song
        // through the playlist's own Add songs sheet.
        app.buttons["library.tab.songs"].tap()
        app.buttons["song.menu.Morning Light"].tap()
        Thread.sleep(forTimeInterval: 1.5)
        attach(app, "en-12-song-menu")
        // Dismiss the platter: tap empty space until the tabs are reachable again.
        for _ in 0..<3 where !app.buttons["library.tab.playlists"].isHittable {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.73)).tap()
            Thread.sleep(forTimeInterval: 1.2)
        }
        XCTAssertTrue(app.buttons["library.tab.playlists"].isHittable, "the song menu closed")

        app.buttons["library.tab.playlists"].tap()
        XCTAssertTrue(tapIdentifier(app, "playlist.row.Road Trip"), "the playlist row opens")
        XCTAssertTrue(app.buttons["playlist.addSongs"].waitForExistence(timeout: 10), "playlist offers Add songs")
        app.buttons["playlist.addSongs"].tap()
        XCTAssertTrue(
            app.buttons["playlist.addSong.Morning Light"].firstMatch.waitForExistence(timeout: 10),
            "the add-songs sheet lists the library"
        )
        app.buttons["playlist.addSong.Morning Light"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 1.0)
        attach(app, "en-13-add-songs")
        app.buttons["playlist.addSongs.done"].tap()
        XCTAssertTrue(
            app.buttons["song.row.Morning Light"].firstMatch.waitForExistence(timeout: 10),
            "the song is inside the playlist"
        )
        attach(app, "en-14-playlist-detail")

        // Settings
        app.buttons["nav.home"].tap()
        app.buttons["home.settings"].tap()
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 10))
        attach(app, "en-15-settings")
        app.buttons["settings.language.ar"].tap()
        XCTAssertTrue(app.staticTexts["الإعدادات"].waitForExistence(timeout: 10), "language switch to Arabic")
        attach(app, "en-16-settings-arabic")
        app.buttons["settings.language.en"].tap()
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 10), "language switch back to English")
        app.buttons["settings.close"].tap()

        // Statistics after the listening above
        app.buttons["home.stats"].tap()
        XCTAssertTrue(app.staticTexts["Statistics"].waitForExistence(timeout: 10))
        attach(app, "en-17-statistics")
    }

    // MARK: - Arabic RTL

    func testArabicRightToLeftJourney() {
        let app = launchApp(language: "ar")
        XCTAssertTrue(app.buttons["nav.home"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts["مرحبًا، أهلًا بك!"].waitForExistence(timeout: 15))
        attach(app, "ar-01-home")

        app.buttons["nav.library"].tap()
        let title = app.staticTexts["library.title"]
        XCTAssertTrue(title.waitForExistence(timeout: 10))
        XCTAssertEqual(title.label, "المكتبة")
        // Right-to-left: the title sits in the right half of the screen.
        let window = app.windows.firstMatch.frame
        XCTAssertGreaterThan(title.frame.midX, window.midX, "library title is laid out right-to-left")
        attach(app, "ar-02-library")

        app.buttons["song.row.Morning Light"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["player.title"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 2.0)
        attach(app, "ar-03-player")

        app.buttons["player.lyrics"].tap()
        XCTAssertTrue(app.buttons["lyrics.close"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertTrue(anyLyricLineVisible(app), "Arabic lyrics screen showing the .lrc lines")
        attach(app, "ar-04-lyrics")
        app.buttons["lyrics.close"].tap()
        app.buttons["player.close"].tap()

        app.buttons["nav.home"].tap()
        app.buttons["home.settings"].tap()
        XCTAssertTrue(app.staticTexts["الإعدادات"].waitForExistence(timeout: 10))
        attach(app, "ar-05-settings")
        app.buttons["settings.close"].tap()

        app.buttons["home.search"].tap()
        XCTAssertTrue(app.textFields["search.field"].waitForExistence(timeout: 10))
        attach(app, "ar-06-search")
    }

    // MARK: - System file picker

    /// Taps the real import button and records what the system picker shows. The
    /// picker is out-of-process, so this is best effort: the screenshot is the
    /// evidence, and the copy/scan path itself is covered by the unit tests.
    func testImportOpensTheSystemFilePicker() {
        let app = launchApp(language: "en")
        XCTAssertTrue(app.buttons["nav.library"].waitForExistence(timeout: 30))
        app.buttons["nav.library"].tap()
        XCTAssertTrue(app.buttons["library.import"].waitForExistence(timeout: 10))
        app.buttons["library.import"].tap()
        Thread.sleep(forTimeInterval: 3.0)
        attach(app, "en-17-file-picker")

        _ = tapAny(app, ["On My iPhone", "Browse", "Recents"], timeout: 4)
        Thread.sleep(forTimeInterval: 1.5)
        attach(app, "en-18-file-picker-browse")
        _ = tapAny(app, ["Bemo Play"], timeout: 3)
        Thread.sleep(forTimeInterval: 1.5)
        attach(app, "en-19-file-picker-app-folder")

        if tapAny(app, ["Morning Light", "Nour - Morning Light.wav"], timeout: 3) {
            Thread.sleep(forTimeInterval: 2.0)
            attach(app, "en-20-after-pick")
        } else {
            _ = tapAny(app, ["Cancel"], timeout: 2)
        }
    }

    // MARK: - The features the Android app has and this build must match

    /// Proves, on the simulator, the four functions added for parity with Android:
    /// saved bookmarks (save a position, then jump back to it), playback speed,
    /// the duplicate finder and the Folders tab.
    func testParityFeaturesJourney() {
        let app = launchApp(language: "en")
        XCTAssertTrue(app.buttons["nav.home"].waitForExistence(timeout: 30), "app launched")

        // 1. Save a bookmark mid-track, then change the playback speed.
        app.buttons["nav.library"].tap()
        XCTAssertTrue(app.buttons["song.row.Kareem - Night Drive"].waitForExistence(timeout: 10))
        app.buttons["song.row.Kareem - Night Drive"].tap()
        XCTAssertTrue(app.staticTexts["player.title"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["player.title"].label, "Kareem - Night Drive")

        let slider = app.sliders["player.slider"]
        XCTAssertTrue(slider.waitForExistence(timeout: 10))
        slider.adjust(toNormalizedSliderPosition: 0.6)
        Thread.sleep(forTimeInterval: 1.2)

        XCTAssertTrue(app.buttons["player.bookmark"].waitForExistence(timeout: 5), "the player offers a bookmark button")
        app.buttons["player.bookmark"].tap()
        Thread.sleep(forTimeInterval: 0.8)

        let speed = app.buttons["player.speed"]
        XCTAssertTrue(speed.waitForExistence(timeout: 5), "the player offers a speed control")
        let speedBefore = speed.label
        XCTAssertTrue(speedBefore.contains("×"), "the speed control shows the current rate (\(speedBefore))")
        speed.tap()
        Thread.sleep(forTimeInterval: 0.6)
        XCTAssertNotEqual(speed.label, speedBefore, "the speed control moved to the next rate")
        XCTAssertTrue(speed.label.contains("×"))
        attach(app, "en-21-bookmark-and-speed")
        app.buttons["player.close"].tap()

        // 2. Duplicate finder: the seeded Archive copy of Morning Light is found,
        //    then removed so only one copy is left.
        app.buttons["nav.home"].tap()
        app.buttons["home.settings"].tap()
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["settings.duplicates"].waitForExistence(timeout: 5), "settings lists the duplicate finder")
        app.buttons["settings.duplicates"].tap()
        XCTAssertTrue(
            app.staticTexts["duplicates.group.Morning Light"].waitForExistence(timeout: 10),
            "the duplicate pair is reported"
        )
        attach(app, "en-22-duplicates")
        XCTAssertTrue(tapIdentifier(app, "duplicates.delete.Morning Light"), "the group offers to delete the extra copies")
        XCTAssertTrue(tapAny(app, ["Keep one, delete the rest"], timeout: 6), "the confirmation dialog appears")
        let cleared = app.descendants(matching: .any).matching(identifier: "duplicates.empty").firstMatch
        XCTAssertTrue(
            cleared.waitForExistence(timeout: 10),
            "no duplicates are left after deleting the extra copy"
        )
        attach(app, "en-23-duplicates-cleared")
        app.buttons["duplicates.close"].tap()

        // 3. The saved bookmark is listed and jumps back to that position.
        XCTAssertTrue(app.buttons["settings.bookmarks"].waitForExistence(timeout: 10), "settings lists the bookmarks screen")
        app.buttons["settings.bookmarks"].tap()
        XCTAssertTrue(
            app.staticTexts["bookmarks.group.Kareem - Night Drive"].waitForExistence(timeout: 10),
            "the bookmark is grouped under its song"
        )
        attach(app, "en-24-bookmarks")
        XCTAssertTrue(tapIdentifier(app, "bookmarks.row.Kareem - Night Drive.0"), "the bookmark row opens the player")
        XCTAssertTrue(app.staticTexts["player.title"].waitForExistence(timeout: 15))
        XCTAssertEqual(app.staticTexts["player.title"].label, "Kareem - Night Drive")
        let elapsed = app.staticTexts["player.elapsed"]
        XCTAssertTrue(elapsed.waitForExistence(timeout: 10))
        XCTAssertNotEqual(elapsed.label, "0:00", "the player resumed at the bookmarked position")
        attach(app, "en-25-bookmark-jump")
        app.buttons["player.close"].tap()

        // 4. Folders tab: the library by folder, and a folder's own contents.
        app.buttons["nav.library"].tap()
        XCTAssertTrue(app.buttons["library.tab.folders"].waitForExistence(timeout: 10), "the library has a Folders tab")
        app.buttons["library.tab.folders"].tap()
        XCTAssertTrue(app.buttons["folder.row.Archive"].waitForExistence(timeout: 10), "the Archive folder is listed")
        attach(app, "en-26-folders")
        app.buttons["folder.row.Archive"].tap()
        XCTAssertTrue(app.staticTexts["folder.title"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["folder.title"].label, "Archive")
        XCTAssertTrue(
            app.buttons["song.row.Morning Light"].firstMatch.waitForExistence(timeout: 10),
            "the folder lists the song inside it"
        )
        attach(app, "en-27-folder-detail")
    }


    // MARK: - Palette styles and song info editing

    func testThemeAndTagEditingJourney() {
        let app = launchApp(language: "en")
        XCTAssertTrue(app.buttons["nav.home"].waitForExistence(timeout: 30), "app launched")

        // 1. Edit a song's information from the player.
        app.buttons["nav.library"].tap()
        XCTAssertTrue(app.buttons["song.row.Kareem - Night Drive"].waitForExistence(timeout: 10))
        app.buttons["song.row.Kareem - Night Drive"].tap()
        XCTAssertTrue(app.staticTexts["player.title"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["player.editInfo"].waitForExistence(timeout: 5), "the player offers Edit info")
        app.buttons["player.editInfo"].tap()

        let titleField = app.textFields["edit.title.field"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 10), "the song info sheet opens")
        attach(app, "en-28-edit-song")
        titleField.tap()
        if let current = titleField.value as? String, !current.isEmpty {
            titleField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: current.count))
        }
        titleField.typeText("Night Drive Edited")
        app.buttons["edit.save"].tap()

        let playerTitle = app.staticTexts["player.title"]
        XCTAssertTrue(playerTitle.waitForExistence(timeout: 10))
        expectation(for: NSPredicate(format: "label == %@", "Night Drive Edited"), evaluatedWith: playerTitle)
        waitForExpectations(timeout: 10)
        attach(app, "en-29-edited-player")
        app.buttons["player.close"].tap()

        // 2. The library shows the new title, and the edit survives a relaunch.
        XCTAssertTrue(
            app.buttons["song.row.Night Drive Edited"].waitForExistence(timeout: 10),
            "the library shows the edited title"
        )
        attach(app, "en-30-edited-library")

        app.terminate()
        app.launch()
        XCTAssertTrue(app.buttons["nav.home"].waitForExistence(timeout: 30))
        app.buttons["nav.library"].tap()
        XCTAssertTrue(
            app.buttons["song.row.Night Drive Edited"].waitForExistence(timeout: 15),
            "the edit is still there after relaunching the app"
        )

        // 3. Palette styles.
        app.buttons["nav.home"].tap()
        app.buttons["home.settings"].tap()
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["settings.theme.ocean"].waitForExistence(timeout: 10), "settings lists the palette styles")
        app.buttons["settings.theme.ocean"].tap()
        Thread.sleep(forTimeInterval: 1.0)
        attach(app, "en-31-theme-ocean")
        XCTAssertTrue(app.buttons["settings.theme.mint"].waitForExistence(timeout: 5))
        app.buttons["settings.theme.mint"].tap()
        Thread.sleep(forTimeInterval: 0.8)
        attach(app, "en-32-theme-mint")
        app.buttons["settings.theme.bemo"].tap()
        Thread.sleep(forTimeInterval: 0.8)
        attach(app, "en-33-theme-bemo")
        app.buttons["settings.close"].tap()
    }

}
