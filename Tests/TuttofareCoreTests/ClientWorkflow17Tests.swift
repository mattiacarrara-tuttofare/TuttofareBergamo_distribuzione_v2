import XCTest
@testable import TuttofareCore
final class ClientWorkflow17Tests:XCTestCase {
    func snapshot()throws->Workspace {try JSONDecoder().decode(Workspace.self,from:Data(contentsOf:Bundle.module.url(forResource:"cloud-operations-snapshot",withExtension:"json")!))}
    func testQuoteStageIncludesOldAndFutureQuotesButNotAcceptedJobs()throws {
        var w=try snapshot();let now=RomeDate.parse("2026-11-19T10:00:00+01:00")!;w.tasks=[];w.visits=[]
        var p=w.practices[0];p.status="waiting";p.decision="pending";p.quote_sent_at="2026-10-01T10:00:00+02:00";p.next_followup_at=nil;p.id="waiting";p.last_name="Rossi"
        var job=p;job.id="job";job.status="working";job.decision="accepted"
        var future=p;future.id="future";future.status="quote";future.survey_at="2027-03-03T09:00:00+01:00";future.survey_completed_at=nil
        w.practices=[job,future,p]
        XCTAssertEqual(ClientAgenda.find(in:w,stage:"Preventivi",now:now).map(\.id),["waiting","future"])
        XCTAssertEqual(ClientAgenda.find(in:w,query:"Rossi",stage:"Lavori",now:now).map(\.id),["job"])
        XCTAssertEqual(ClientAgenda.quoteGroup(p,now:now),"Da sollecitare")
        p.next_followup_at="2026-11-21T10:00:00+01:00";XCTAssertEqual(ClientAgenda.quoteGroup(p,now:now),"In attesa di risposta")
        p.status="organize";XCTAssertNil(ClientAgenda.followupDate(p));XCTAssertEqual(p.directoryGroup,"Lavori")
    }
    func testUntimedTasksNeverOccupyCalendarAndRetainDeadlineLabel()throws {
        var w=try snapshot();w.practices=[];w.calendar=[];w.visits=[]
        var item=try XCTUnwrap(w.reminders.first);item.kind="quick";item.status="open";item.due_at=nil;item.due_on=nil;item.snoozed_until=nil;w.reminders=[item]
        XCTAssertTrue(Agenda.events(in:w).isEmpty);XCTAssertTrue(item.scheduleLabel.hasPrefix("Senza scadenza"))
        item.due_on="2026-11-20";w.reminders=[item];XCTAssertTrue(Agenda.events(in:w).isEmpty);XCTAssertTrue(item.scheduleLabel.hasPrefix("Entro"))
        item.due_on=nil;item.due_at="2026-11-20T09:00:00+01:00";w.reminders=[item]
        XCTAssertTrue(Agenda.events(in:w).isEmpty);XCTAssertTrue(item.scheduleLabel.hasPrefix("Scadenza"))
    }
    func testBookingContactLimits()throws {
        var draft=BookingDraft();draft.firstName="Nome";draft.lastName="Cognome";draft.address="Via prova";draft.request="Sopralluogo";draft.phone="3331";draft.contactName="Custode";draft.contactPhone="3332";XCTAssertNoThrow(try draft.validate());draft.contactPhone=String(repeating:"1",count:81);XCTAssertThrowsError(try draft.validate())
    }
}
