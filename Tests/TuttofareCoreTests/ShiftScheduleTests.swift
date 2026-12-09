import XCTest
@testable import TuttofareCore
final class ShiftScheduleTests:XCTestCase {
    private func date(_ text:String)->Date{RomeDate.parse(text)!}
    private func grant()throws->AutoTurnGrant{try JSONDecoder().decode(AutoTurnGrant.self,from:Data(#"{"token":"example","user_id":"example","days":[1,2,3,4,5],"expires_at":"2027-06-01T00:00:00Z"}"#.utf8))}
    func testBoundariesPauseAndWeekends()throws{
        var g=try grant()
        XCTAssertFalse(ShiftSchedule.allowed(g,at:date("2026-11-18T06:59:59Z")))
        XCTAssertTrue(ShiftSchedule.allowed(g,at:date("2026-11-18T07:00:00Z")))
        XCTAssertFalse(ShiftSchedule.allowed(g,at:date("2026-11-18T17:00:00Z")))
        XCTAssertFalse(ShiftSchedule.allowed(g,at:date("2026-11-21T09:00:00Z")))
        g.paused="2026-11-18";XCTAssertFalse(ShiftSchedule.allowed(g,at:date("2026-11-18T09:00:00Z")))
        XCTAssertTrue(ShiftSchedule.allowed(g,at:date("2026-11-19T09:00:00Z")))
        g.expires_at="2026-11-19T09:00:00Z";XCTAssertFalse(ShiftSchedule.allowed(g,at:date("2026-11-19T09:00:00Z")))
    }
    func testNextWorkingMorningAcrossDaylightSaving()throws{
        let g=try grant()
        XCTAssertEqual(ShiftSchedule.nextStart(g,after:date("2027-03-26T18:00:00Z")),date("2027-03-29T06:00:00Z"))
    }
}
