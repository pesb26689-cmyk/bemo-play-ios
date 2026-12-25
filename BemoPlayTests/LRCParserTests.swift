import XCTest
import UIKit

final class LRCParserTests: XCTestCase {
    func testParsesTimestamps() {
        let text = """
        [00:12.30]First line
        [00:15.00]Second line
        [01:02.50]Third line
        """
        let lyrics = LRCParser.parse(text)
        XCTAssertTrue(lyrics.isSynced)
        XCTAssertEqual(lyrics.lines.count, 3)
        XCTAssertEqual(lyrics.lines[0].time, 12.3, accuracy: 0.001)
        XCTAssertEqual(lyrics.lines[1].time, 15.0, accuracy: 0.001)
        XCTAssertEqual(lyrics.lines[2].time, 62.5, accuracy: 0.001)
        XCTAssertEqual(lyrics.lines[1].text, "Second line")
    }

    func testAppliesOffset() {
        let text = """
        [offset:+500]
        [00:10.00]Shifted
        """
        let lyrics = LRCParser.parse(text)
        XCTAssertEqual(lyrics.lines.first?.time ?? 0, 10.5, accuracy: 0.001)
    }

    func testMultipleTimestampsOnOneLine() {
        let lyrics = LRCParser.parse("[00:05.00][00:20.00]Chorus")
        XCTAssertEqual(lyrics.lines.count, 2)
        XCTAssertEqual(lyrics.lines[0].text, "Chorus")
        XCTAssertEqual(lyrics.lines[1].time, 20.0, accuracy: 0.001)
    }

    func testPlainTextIsUnsynced() {
        let lyrics = LRCParser.parse("line one\nline two")
        XCTAssertFalse(lyrics.isSynced)
        XCTAssertEqual(lyrics.lines.count, 2)
        XCTAssertEqual(lyrics.lines[0].text, "line one")
    }

    func testSerialiseRoundTrip() {
        let original = "[00:05.00]One\n[00:09.50]Two"
        let parsed = LRCParser.parse(original)
        let serialised = LRCParser.serialise(parsed)
        let reparsed = LRCParser.parse(serialised)
        XCTAssertEqual(reparsed.lines.map { $0.text }, ["One", "Two"])
        XCTAssertEqual(reparsed.lines[1].time, 9.5, accuracy: 0.02)
    }

    func testActiveLineIndex() {
        let lyrics = LRCParser.parse("[00:01.00]A\n[00:05.00]B\n[00:09.00]C")
        XCTAssertNil(lyrics.activeLineIndex(at: 0.5))
        XCTAssertEqual(lyrics.activeLineIndex(at: 5.5), 1)
        XCTAssertEqual(lyrics.activeLineIndex(at: 60), 2)
    }
}

final class FileNameParserTests: XCTestCase {
    func testArtistDashTitle() {
        let parsed = FileNameParser.parse("Nour - Morning Light.wav")
        XCTAssertEqual(parsed.artist, "Nour")
        XCTAssertEqual(parsed.title, "Morning Light")
    }

    func testTrackNumberPrefix() {
        let parsed = FileNameParser.parse("03 - Kareem - Night Drive.mp3")
        XCTAssertEqual(parsed.trackNumber, 3)
        XCTAssertEqual(parsed.artist, "Kareem")
        XCTAssertEqual(parsed.title, "Night Drive")
    }

    func testPlainName() {
        let parsed = FileNameParser.parse("Untitled Track.m4a")
        XCTAssertEqual(parsed.title, "Untitled Track")
        XCTAssertEqual(parsed.artist, "")
    }
}

final class FormattersTests: XCTestCase {
    func testTrackCountUsesTheSingularForOne() {
        XCTAssertEqual(Formatters.trackCount(1, language: "en"), "1 song")
        XCTAssertEqual(Formatters.trackCount(4, language: "en"), "4 songs")
        XCTAssertEqual(Formatters.trackCount(1, language: "ar"), "ملف واحد")
        XCTAssertEqual(Formatters.trackCount(4, language: "ar"), "4 ملفات")
    }

    func testTimeFormatting() {
        XCTAssertEqual(Formatters.time(0), "0:00")
        XCTAssertEqual(Formatters.time(7), "0:07")
        XCTAssertEqual(Formatters.time(187), "3:07")
        XCTAssertEqual(Formatters.time(3725), "1:02:05")
        XCTAssertEqual(Formatters.time(-4), "0:00")
    }
}
