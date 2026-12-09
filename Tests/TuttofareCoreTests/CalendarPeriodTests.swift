import XCTest
@testable import TuttofareCore

final class CalendarPeriodTests:XCTestCase {
    func testWholeDaysAreCivilDaysAcrossDaylightSaving()throws {
        var p=CalendarPeriod(start:try XCTUnwrap(RomeDate.parse("2027-03-28T08:00:00+02:00")))
        p.setAllDay(true)
        XCTAssertEqual(p.minutes,23*60);XCTAssertTrue(p.valid)
        XCTAssertEqual(p.data["end_day"],"2027-03-28")
        p.moveStart(to:try XCTUnwrap(RomeDate.parse("2027-10-31T12:00:00+01:00")))
        XCTAssertEqual(p.minutes,25*60)
        p.end=RomeDate.calendar.date(byAdding:.day,value:4,to:p.start)!
        XCTAssertEqual(p.minutes,5*1440+60);XCTAssertTrue(p.valid)
    }
    func testRangeValidationAndChangingStartKeepsDuration()throws {
        var p=CalendarPeriod(start:try XCTUnwrap(RomeDate.parse("2027-01-04T08:00:00+01:00")),minutes:60)
        p.moveStart(to:try XCTUnwrap(RomeDate.parse("2027-01-06T11:00:00+01:00")))
        XCTAssertEqual(p.minutes,60)
        p.end=p.start.addingTimeInterval(-60);XCTAssertFalse(p.valid)
        p.end=p.start.addingTimeInterval(32*86400);XCTAssertFalse(p.valid)
        p.end=p.start.addingTimeInterval(17*60);XCTAssertFalse(p.valid)
    }
    func testFullDayIsInAgendaButNotHourlyGridAndDoesNotRequireClient()throws {
        let url=try XCTUnwrap(Bundle.module.url(forResource:"cloud-operations-snapshot",withExtension:"json"))
        var w=try JSONDecoder().decode(Workspace.self,from:Data(contentsOf:url))
        w.calendar=[CalendarItem(all_day:true,id:"week",scope:"team",title:"Cologno",notes:"",assignee:"Mattia",due:"2027-01-03T23:00:00Z",duration_minutes:5*1440,special_notes:"",done:0)]
        let e=try XCTUnwrap(Agenda.events(in:w).first{$0.id=="calendar-week"})
        XCTAssertTrue(e.allDay);XCTAssertNil(e.practiceID);XCTAssertTrue(Agenda.matches(e,scope:"Clienti"))
        XCTAssertTrue(CalendarLayout.blocks([e],day:e.starts,startHour:7,endHour:20).isEmpty)
        XCTAssertTrue(e.scheduleLabel.contains("Tutto il giorno"))
    }
}
