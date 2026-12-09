import XCTest
@testable import TuttofareCore

final class DateTimeSelectionTests:XCTestCase {
    func testSelectedItalianTimePreservesWinterAndSummerOffsets() throws {
        let winter=try XCTUnwrap(RomeDate.parse("2026-11-16T12:00:00Z")),summer=try XCTUnwrap(RomeDate.parse("2026-07-16T12:00:00Z"))
        XCTAssertEqual(DateTimeSelection.date(day:winter,hour:9,minute:15),RomeDate.parse("2026-11-16T08:15:00Z"))
        XCTAssertEqual(DateTimeSelection.date(day:summer,hour:9,minute:15),RomeDate.parse("2026-07-16T07:15:00Z"))
    }
    func testUnavailableSpringClockTimeAndInvalidComponentsAreRejected() throws {
        let day=try XCTUnwrap(RomeDate.parse("2026-03-29T12:00:00Z"))
        XCTAssertNil(DateTimeSelection.date(day:day,hour:2,minute:30));XCTAssertNil(DateTimeSelection.date(day:day,hour:24,minute:0));XCTAssertNil(DateTimeSelection.date(day:day,hour:9,minute:60))
        XCTAssertNotNil(DateTimeSelection.date(day:day,hour:3,minute:0))
    }
}
