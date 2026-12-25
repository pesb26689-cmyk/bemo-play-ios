import XCTest

final class FormattersTests: XCTestCase {
    func testTrackCountUsesTheSingularForOne() {
        XCTAssertEqual(Formatters.trackCount(1, language: "en"), "1 song")
        XCTAssertEqual(Formatters.trackCount(4, language: "en"), "4 songs")
        XCTAssertEqual(Formatters.trackCount(1, language: "ar"), "ملف واحد")
        XCTAssertEqual(Formatters.trackCount(4, language: "ar"), "4 ملفات")
    }

    func testTimeFormatting() {
        XCTAssertEqual(Formatters.time(0), "0:00")
        XCTAssertEqual(Formatters.time(65), "1:05")
    }
}
