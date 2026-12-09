import XCTest
@testable import TuttofareCore

final class DailyReportTests:XCTestCase {
    func testDailyIdentityAndMultidayCivilOverlap() throws {
        let start=try XCTUnwrap(RomeDate.parse("2026-03-28T00:00:00+01:00")),end=try XCTUnwrap(RomeDate.parse("2026-03-30T00:00:00+02:00"))
        let e=AgendaEvent(id:"work-1",title:"Rossi Mario",detail:"Elettrico",person:"Ale",starts:start,ends:end,practiceID:"1",special:"",kind:"Intervento",allDay:true)
        let first=try XCTUnwrap(DailyReportEntry.preview(events:[e],day:"2026-03-28",person:"Ale",actor:"Ale").first)
        let second=try XCTUnwrap(DailyReportEntry.preview(events:[e],day:"2026-03-29",person:"Ale",actor:"Ale").first)
        XCTAssertNotEqual(first.id,second.id);XCTAssertEqual(second.practice,"1");XCTAssertEqual(second.timeLabel,"Tutta la giornata")
        XCTAssertTrue(DailyReportEntry.preview(events:[e],day:"2026-03-30",person:"Ale",actor:"Ale").isEmpty)
        XCTAssertTrue(DailyReportEntry.preview(events:[e],day:"2026-03-29",person:"Mattia",actor:"Mattia").isEmpty)
    }
    func testCloudEntryDecodesDraftWithoutAssumingCompleted()throws {
        let json=#"{"day":"2026-11-20","person":"Ale","event_key":"work-1","title":"Rossi Mario","detail":"Prese","kind":"Intervento","starts":"2026-11-19T22:00:00+01:00","ends":"2026-11-20T10:00:00+01:00","practice":"1","report_id":null,"outcome":null,"notes":"Manca il pezzo","version":0,"updated":null,"all_day":false,"editable":true,"source_changed":false}"#
        let e=try JSONDecoder().decode(DailyReportEntry.self,from:Data(json.utf8))
        XCTAssertNil(e.status);XCTAssertEqual(e.timeLabel,"00:00 – 10:00");XCTAssertEqual(e.notes,"Manca il pezzo")
        XCTAssertEqual(DailyOutcome.continuing.label,"Da continuare")
    }
    func testOfficeAndUnassignedEventsAreNotOperativeReports()throws {
        let start=try XCTUnwrap(RomeDate.parse("2026-11-20T08:00:00+01:00"))
        let office=AgendaEvent(id:"office",title:"Pagamento",detail:"",person:"Mattia",starts:start,ends:start.addingTimeInterval(3600),special:"",kind:"Ufficio")
        var gray=office;gray.kind="Impegni del team";gray.person=""
        XCTAssertTrue(DailyReportEntry.preview(events:[office,gray],day:"2026-11-20",person:nil,actor:"Mattia").isEmpty)
    }
}
