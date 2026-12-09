import XCTest
@testable import TuttofareCore
final class ClientAgendaTests:XCTestCase {
    func snapshot()throws->Workspace {try JSONDecoder().decode(Workspace.self,from:Data(contentsOf:Bundle.module.url(forResource:"cloud-operations-snapshot",withExtension:"json")!))}
    func testWeekPrioritiesSearchAndUndatedRemainReachable()throws {
        var w=try snapshot();w.tasks=[];w.visits=[];let now=RomeDate.parse("2026-11-18T12:00:00+01:00")!
        var base=w.practices[0];base.status="quote";base.survey_completed_at=nil;base.intake_type="quote";base.survey_cancelled=false;base.appointment=nil;base.material_plan=nil;base.urgent=false
        var thisWeek=base;thisWeek.id="this";thisWeek.survey_at="2026-11-19T10:00:00+01:00"
        var later=base;later.id="later";later.survey_at="2026-12-03T10:00:00+01:00";later.last_name="Rossi"
        var urgent=later;urgent.id="urgent";urgent.urgent=true
        var archived=later;archived.id="closed";archived.status="closed"
        var noDate=base;noDate.id="undated";noDate.survey_at=nil
        w.practices=[later,archived,thisWeek,urgent,noDate]
        XCTAssertEqual(ClientAgenda.find(in:w,now:now).map(\.id),["urgent","this"])
        XCTAssertEqual(Set(ClientAgenda.find(in:w,period:"Tutti aperti",now:now).map(\.id)),Set(["urgent","this","later","undated"]))
        XCTAssertTrue(ClientAgenda.find(in:w,query:"Rossi",now:now).contains{$0.id=="closed"})
        XCTAssertEqual(ClientAgenda.find(in:w,period:"Archivio",now:now).map(\.id),["closed"])
    }
    func testSundayDoesNotIncludeNextMondayAndCancelledDatesDoNotReappear()throws {
        var w=try snapshot();w.tasks=[];w.visits=[];var p=w.practices[0]
        p.status="quote";p.survey_completed_at=nil;p.intake_type="quote";p.survey_at="2026-11-23T08:00:00+01:00";p.survey_cancelled=false;p.appointment=nil;p.material_plan=nil;p.urgent=false;w.practices=[p]
        XCTAssertTrue(ClientAgenda.find(in:w,now:RomeDate.parse("2026-11-22T19:00:00+01:00")!).isEmpty)
        p.survey_cancelled=true;w.practices=[p];XCTAssertNil(ClientAgenda.date(p,in:w))
        XCTAssertEqual(ClientAgenda.group(p,in:w),"Da programmare")
    }
    func testVisiblePhaseDoesNotMistakeWaitingForAnAcceptedJob()throws {
        var p=try snapshot().practices[0];p.status="waiting";XCTAssertEqual(ClientAgenda.phase(p),1)
        p.status="organize";XCTAssertEqual(ClientAgenda.phase(p),2)
        p.status="working";XCTAssertEqual(ClientAgenda.phase(p),2)
        p.status="documents";XCTAssertEqual(ClientAgenda.phase(p),3)
    }
    func testSummerWorkDaysUseRomeTimeAndPhoneIgnoresFormatting()throws {
        var w=try snapshot();w.tasks=[];w.visits=[];var p=w.practices[0]
        p.status="working";p.appointment=nil;p.survey_at=nil;p.phone="+39 333 123 4567"
        p.material_plan=MaterialPlan(dates:["2026-07-15"],checks:[:],recipient:"Ale",enabled:true);w.practices=[p]
        let date=ClientAgenda.date(p,in:w,now:RomeDate.parse("2026-07-14T10:00:00+02:00")!)!
        XCTAssertEqual(RomeDate.calendar.component(.hour,from:date),8)
        XCTAssertEqual(ClientAgenda.find(in:w,query:"3331234567").map(\.id),[p.id])
    }

}
