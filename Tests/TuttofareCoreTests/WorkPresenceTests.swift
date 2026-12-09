import XCTest
@testable import TuttofareCore
final class WorkPresenceTests:XCTestCase {
    func testExpiredAndStaleLocationsNeverAppearCurrent()throws {
        var p=try JSONDecoder().decode(WorkPresence.self,from:Data(#"{"id":"example","name":"Ale","state":"travel","active":true,"fresh":true,"expires_at":"2026-11-17T17:00:00Z","captured_at":"2026-11-17T09:59:00Z","latitude":45.7,"longitude":9.6}"#.utf8))
        let now=RomeDate.parse("2026-11-17T10:00:00Z")!
        XCTAssertTrue(p.isCurrent(now));p.fresh=false;XCTAssertFalse(p.isCurrent(now));p.fresh=true
        XCTAssertFalse(p.isCurrent(now.addingTimeInterval(300)))
        p.captured_at="2026-11-17T10:01:00Z";XCTAssertFalse(p.isCurrent(now))
        p.captured_at="2026-11-17T09:59:00Z";p.expires_at="2026-11-17T10:00:00Z";XCTAssertFalse(p.isCurrent(now))
        var w=PreviewWorkspace().data;w.presence=[p];XCTAssertNil(w.withoutPresence.presence);XCTAssertEqual(w.presence?.count,1)
    }
}
