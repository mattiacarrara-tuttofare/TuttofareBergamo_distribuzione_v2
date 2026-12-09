import XCTest
@testable import TuttofareCore

final class WeekOverviewTests: XCTestCase {
    private func event(_ id:String,_ start:String,_ end:String,person:String="Mattia",special:String="")->AgendaEvent {
        AgendaEvent(id:id,title:"Prova",detail:"",person:person,starts:RomeDate.parse(start)!,ends:RomeDate.parse(end)!,practiceID:nil,special:special,kind:"Intervento")
    }
    func testFullWeekKeepsEmptyDaysAndUniqueAppointmentsAcrossMidnight() {
        let night=event("night","2026-11-12T22:30:00Z","2026-11-13T00:30:00Z",person:"Ale")
        let week=WeekOverview(events:[night,night,event("next","2026-11-15T23:00:00Z","2026-11-16T00:00:00Z")],containing:RomeDate.parse("2026-11-15T12:00:00Z")!)
        XCTAssertEqual(week.days.count,7)
        XCTAssertEqual(RomeDate.calendar.component(.weekday,from:week.days[0].day),2)
        XCTAssertEqual(week.total,1);XCTAssertEqual(week.busyDays,2)
        XCTAssertEqual(week.days.map(\.count),[0,0,0,1,1,0,0])
        XCTAssertEqual(week.days[3].ale,1)
    }
    func testRomeClockChangeAndFilteredColorsDoNotCreateExtraEvents() {
        let sunday=event("day","2026-10-24T22:00:00Z","2026-10-25T23:00:00Z",special:"Accesso da confermare")
        let week=WeekOverview(events:[sunday],containing:RomeDate.parse("2026-10-25T12:00:00Z")!)
        XCTAssertEqual(week.total,1);XCTAssertEqual(week.days.map(\.count),[0,0,0,0,0,0,1])
        XCTAssertEqual(week.days[6].special,1);XCTAssertEqual(week.days[6].mattia,0)
        let filtered=WeekOverview(events:[],containing:week.days[0].day)
        XCTAssertEqual(filtered.total,0);XCTAssertEqual(filtered.busyDays,0)
    }
}
