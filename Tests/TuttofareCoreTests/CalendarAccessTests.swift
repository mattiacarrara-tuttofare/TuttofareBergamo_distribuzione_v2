import XCTest
@testable import TuttofareCore

final class CalendarAccessTests:XCTestCase {
    func testOfficeCanAssignEveryoneWithoutOpeningPrivateTechnicalCalendar() {
        XCTAssertEqual(CalendarAccess.people(in:"team",for:.fabiana),[.mattia,.fabiana,.ale])
        XCTAssertEqual(CalendarAccess.scopes(for:.fabiana),["team","office"])
        XCTAssertEqual(CalendarAccess.people(in:"technical",for:.fabiana),[])
        XCTAssertEqual(CalendarAccess.scopes(for:.mattia),["team","office","technical"])
        XCTAssertEqual(CalendarAccess.people(in:"team",for:.ale),[.mattia,.fabiana,.ale])
        XCTAssertEqual(CalendarAccess.people(in:"office",for:.ale),[])
        XCTAssertEqual(CalendarAccess.scopes(for:.ale),["team","technical"])
    }
    func testStandaloneCourseIsVisibleInAgendaWithItsNotesAndNoPractice()throws {
        let url=try XCTUnwrap(Bundle.module.url(forResource:"cloud-operations-snapshot",withExtension:"json"))
        var w=try JSONDecoder().decode(Workspace.self,from:Data(contentsOf:url))
        w.calendar=[CalendarItem(id:"course",scope:"team",title:"Corso sicurezza",notes:"Sala formazione",assignee:"Ale",due:"2028-02-15T08:00:00Z",duration_minutes:120,special_notes:"",done:0)]
        let event=try XCTUnwrap(Agenda.events(in:w).first{$0.id=="calendar-course"})
        XCTAssertEqual(event.title,"Corso sicurezza");XCTAssertEqual(event.detail,"Sala formazione")
        XCTAssertEqual(event.kind,"Impegni del team");XCTAssertNil(event.practiceID)
    }
    func testGrayUnassignedAndCancelledCustomerDates()throws {
        let url=try XCTUnwrap(Bundle.module.url(forResource:"cloud-operations-snapshot",withExtension:"json"))
        var w=try JSONDecoder().decode(Workspace.self,from:Data(contentsOf:url))
        w.calendar=[CalendarItem(id:"gray",scope:"team",title:"Da assegnare",notes:"",assignee:"",due:"2028-02-15T08:00:00Z",duration_minutes:60,special_notes:"",done:0)]
        let e=try XCTUnwrap(Agenda.events(in:w).first{$0.id=="calendar-gray"});XCTAssertEqual(e.colorHex,"827D77")
        for i in w.practices.indices {w.practices[i].survey_cancelled=true;w.practices[i].work_cancelled=true}
        XCTAssertFalse(Agenda.events(in:w).contains{$0.id.hasPrefix("survey-") || $0.id.hasPrefix("work-")})
    }

}
