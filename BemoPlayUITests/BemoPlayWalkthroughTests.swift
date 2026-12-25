import XCTest

/// Drives the real app in the simulator: seeds real WAV files, walks every
/// screen, plays audio and checks that playback time actually advances.
final class BemoPlayWalkthroughTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launchApp(language: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["BEMO_UITEST_SEED"] = "1"
        app.launchEnvironment["BEMO_UITEST_SCREENSHOTS"] = "1"
        app.launchEnvironment["BEMO_UITEST_LANGUAGE"] = language
        app.launch()
        return app
    }

    private func attach(_ app: XCUIApplication, name: String) {
        let screenshot = app.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testArabicWalkthrough() {
        let app = launchApp(language: "ar")
        XCTAssertTrue(app.buttons["nav.home"].waitForExistence(timeout: 20))

        XCTAssertTrue(app.staticTexts["مرحبًا، أهلًا بك!"].waitForExistence(timeout: 10), "Arabic home greeting")
        attach(app, name: "ar-01-home")

        app.buttons["nav.library"].tap()
        XCTAssertTrue(app.staticTexts["المكتبة"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["song.row.Morning Light"].waitForExistence(timeout: 10), "seeded song is listed")
        attach(app, name: "ar-02-library")

        app.buttons["library.tab.albums"].tap()
        attach(app, name: "ar-03-albums")
        app.buttons["library.tab.playlists"].tap()
        attach(app, name: "ar-04-playlists")
        app.buttons["library.tab.songs"].tap()

        app.buttons["nav.search"].tap()
        let field = app.textFields["search.field"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("Nour")
        XCTAssertTrue(app.buttons["song.row.Morning Light"].waitForExistence(timeout: 10), "search finds the track")
        attach(app, name: "ar-05-search")

        app.buttons["nav.home"].tap()
        app.buttons["home.settings"].tap()
        XCTAssertTrue(app.staticTexts["الإعدادات"].waitForExistence(timeout: 10))
        attach(app, name: "ar-06-settings")
        app.buttons["settings.close"].tap()
    }

    func testEnglishWalkthroughAndLanguageSwitch() {
        let app = launchApp(language: "en")
        XCTAssertTrue(app.buttons["nav.home"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["Hello, welcome!"].waitForExistence(timeout: 10))
        attach(app, name: "en-01-home")

        app.buttons["nav.library"].tap()
        XCTAssertTrue(app.staticTexts["Library"].waitForExistence(timeout: 10))
        attach(app, name: "en-02-library")

        // Switch to Arabic from Settings, then back to English.
        app.buttons["nav.home"].tap()
        app.buttons["home.settings"].tap()
        XCTAssertTrue(app.buttons["settings.language.ar"].waitForExistence(timeout: 10))
        app.buttons["settings.language.ar"].tap()
        XCTAssertTrue(app.staticTexts["الإعدادات"].waitForExistence(timeout: 10), "UI switched to Arabic")
        app.buttons["settings.language.en"].tap()
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 10), "UI switched back to English")
        app.buttons["settings.close"].tap()

        app.buttons["home.stats"].tap()
        XCTAssertTrue(app.staticTexts["Statistics"].waitForExistence(timeout: 10))
        attach(app, name: "en-03-stats")
    }

    func testPlaybackStartsAndProgresses() {
        let app = launchApp(language: "en")
        XCTAssertTrue(app.buttons["nav.library"].waitForExistence(timeout: 20))
        app.buttons["nav.library"].tap()

        let row = app.buttons["song.row.Morning Light"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()

        XCTAssertTrue(app.staticTexts["player.title"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["player.title"].label, "Morning Light")
        attach(app, name: "en-04-player")

        let elapsed = app.staticTexts["player.elapsed"]
        XCTAssertTrue(elapsed.waitForExistence(timeout: 10))
        app.buttons["player.playPause"].tap()

        let first = elapsed.label
        Thread.sleep(forTimeInterval: 2.5)
        let second = elapsed.label
        XCTAssertNotEqual(first, second, "playback time must advance while playing (was \(first))")
        XCTAssertFalse(second.isEmpty)

        app.buttons["player.playPause"].tap()
        Thread.sleep(forTimeInterval: 1.2)
        let paused = elapsed.label
        Thread.sleep(forTimeInterval: 1.2)
        XCTAssertEqual(paused, elapsed.label, "time must freeze while paused")
        attach(app, name: "en-05-player-paused")

        app.buttons["player.lyrics"].tap()
        XCTAssertTrue(app.buttons["lyrics.close"].waitForExistence(timeout: 10))
        attach(app, name: "en-06-lyrics")
        app.buttons["lyrics.close"].tap()
    }
}
