import XCTest
@testable import TuttofareCore

final class OperationsTests:XCTestCase {
    private func snapshot()throws->Workspace{let url=try XCTUnwrap(Bundle.module.url(forResource:"cloud-operations-snapshot",withExtension:"json"));return try JSONDecoder().decode(Workspace.self,from:Data(contentsOf:url))}
    func testActualOperationsSnapshotDecodesRelationships()throws {
        let w=try snapshot()
        XCTAssertFalse(w.reminders.isEmpty);XCTAssertFalse(w.logs.isEmpty);XCTAssertFalse(w.extras.isEmpty);XCTAssertFalse(w.signatures.isEmpty);XCTAssertFalse(w.reservations.isEmpty)
        XCTAssertTrue(w.logs.allSatisfy{l in w.practices.contains{$0.id==l.practice}})
        XCTAssertTrue(w.signatures.allSatisfy{s in w.reports.contains{$0.id==s.report && $0.practice==s.practice}})
        XCTAssertTrue(w.reservations.allSatisfy{r in w.equipment.contains{$0.id==r.equipment}})
        XCTAssertEqual(w.calendar_preferences?.mattia,"DB1025")
        XCTAssertFalse((w.reminder_history ?? []).isEmpty)
        XCTAssertFalse((w.visits ?? []).isEmpty)
    }
    private func event(_ id:String,_ start:String,_ end:String)->AgendaEvent{AgendaEvent(id:id,title:id,detail:"",person:"Mattia",starts:RomeDate.parse(start)!,ends:RomeDate.parse(end)!,practiceID:nil,special:"",kind:"Ufficio")}
    func testOverlappingEventsGetSeparateColumnsButAdjacentEventsDoNot() {
        let day=RomeDate.parse("2027-02-01T00:00:00Z")!
        let a=event("a","2027-02-01T08:00:00Z","2027-02-01T09:00:00Z"),b=event("b","2027-02-01T08:30:00Z","2027-02-01T09:30:00Z"),c=event("c","2027-02-01T09:30:00Z","2027-02-01T10:00:00Z")
        let blocks=CalendarLayout.blocks([a,b,c],day:day,startHour:7,endHour:20)
        XCTAssertEqual(blocks.count,3);XCTAssertEqual(blocks.first{$0.id=="a"}?.columns,2);XCTAssertNotEqual(blocks.first{$0.id=="a"}?.column,blocks.first{$0.id=="b"}?.column);XCTAssertEqual(blocks.first{$0.id=="c"}?.columns,1)
    }
    func testCalendarClipsSpanningEventsAtTheDayBoundary() {
        let day=RomeDate.parse("2027-02-01T12:00:00Z")!
        let e=event("night","2027-01-31T22:30:00Z","2027-02-01T01:00:00Z")
        let b=CalendarLayout.blocks([e],day:day,startHour:0,endHour:24)
        XCTAssertEqual(b.count,1);XCTAssertEqual(b[0].topMinutes,0);XCTAssertEqual(b[0].duration,120)
        XCTAssertTrue(CalendarLayout.blocks([e],day:day,startHour:7,endHour:20).isEmpty)
    }
    func testAutumnRepeatedHourKeepsPositiveDurationVisible() {
        let day=RomeDate.parse("2026-10-25T12:00:00Z")!
        let repeated=event("repeat","2026-10-25T00:45:00Z","2026-10-25T01:15:00Z")
        let blocks=CalendarLayout.blocks([repeated],day:day,startHour:0,endHour:24)
        XCTAssertEqual(blocks.count,1);XCTAssertEqual(blocks.first?.duration,30)
    }
    func testPreviousVisitsAppearInTheSamePracticeHistory()throws {
        let w=try snapshot(),events=Agenda.events(in:w)
        for visit in w.visits ?? [] where RomeDate.parse(w.practices.first{$0.id==visit.practice}?.appointment) != RomeDate.parse(visit.starts) {
            XCTAssertTrue(events.contains{$0.id=="visit-"+visit.id && $0.practiceID==visit.practice})
        }
    }
    func testOnlyConnectivityFailuresAllowCachedAccess() {
        XCTAssertTrue(ConnectionPolicy.permitsCachedWorkspace(after:URLError(.notConnectedToInternet)))
        XCTAssertTrue(ConnectionPolicy.permitsCachedWorkspace(after:URLError(.timedOut)))
        XCTAssertFalse(ConnectionPolicy.permitsCachedWorkspace(after:APIError.forbidden))
        XCTAssertFalse(ConnectionPolicy.permitsCachedWorkspace(after:APIError.signInRequired))
        XCTAssertFalse(ConnectionPolicy.permitsCachedWorkspace(after:APIError.invalidResponse))
        XCTAssertFalse(ConnectionPolicy.permitsCachedWorkspace(after:URLError(.serverCertificateUntrusted)))
        XCTAssertFalse(ConnectionPolicy.permitsCachedWorkspace(after:URLError(.cancelled)))
    }
    func testNotificationPlanFiltersOtherPeopleAndCompletedTasks()throws {
        var w=try snapshot();w.actor.name="Ale"
        let now=RomeDate.parse("2026-01-01T00:00:00Z")!
        let notices=NotificationPlan.make(w,now:now,limit:1000)
        let linkedTasks=Set(notices.filter{$0.link.hasPrefix("task:")}.map{String($0.link.dropFirst(5))})
        XCTAssertTrue(w.tasks.filter{linkedTasks.contains($0.id)}.allSatisfy{$0.assignee=="Ale" && $0.done==0 && $0.cancelled==0})
        XCTAssertTrue(notices.filter{$0.link.hasPrefix("reminder:")}.allSatisfy{n in w.reminders.contains{$0.id==String(n.link.dropFirst(9)) && $0.recipient=="Ale" && $0.status=="open"}})
        XCTAssertEqual(NotificationPlan.make(w,now:now,limit:1).count,min(1,notices.count))
        XCTAssertEqual(Set(notices.map(\.id)).count,notices.count)
    }
    func testAttachmentContextKeepsExplicitParentWithoutUnrelatedIdentifiers() {
        let c=AttachmentContext(practice:"one",task:"task",message:"message")
        XCTAssertEqual(c.fields,["practice":"one","task":"task","message":"message"])
        XCTAssertEqual(AttachmentContext(reminder:"personal").fields,["reminder":"personal"])
    }
    func testCompletedSurveysAndClosedJobsDoNotScheduleNewAlerts()throws {
        var w=try snapshot();w.actor.name="Mattia"
        for i in w.practices.indices{w.practices[i].surveyor="Mattia";w.practices[i].assigned_to="Mattia";w.practices[i].survey_at="2028-01-10T08:00:00Z";w.practices[i].survey_completed_at="2027-01-01T08:00:00Z";w.practices[i].appointment="2028-01-11T08:00:00Z";w.practices[i].status="closed"}
        let notices=NotificationPlan.make(w,now:RomeDate.parse("2027-01-02T08:00:00Z")!,limit:1000)
        XCTAssertFalse(notices.contains{$0.id.hasPrefix("event-survey-") || $0.id.hasPrefix("event-work-") || $0.id.hasPrefix("event-visit-")})
    }
    func testMaterialRemindersUseRomeEveningAndStopOnConfirmation()throws {
        var w=try snapshot();w.actor.name="Ale"
        for i in w.practices.indices {w.practices[i].material_plan=nil}
        w.practices[0].status="working"
        w.practices[0].material_plan=try JSONDecoder().decode(MaterialPlan.self,from:Data(#"{"enabled":true,"recipient":"Ale","dates":["2027-03-29"],"checks":{}}"#.utf8))
        let now=RomeDate.parse("2027-03-28T15:00:00Z")!
        var notices=NotificationPlan.make(w,now:now,limit:10000).filter{$0.id.hasPrefix("material-")}
        XCTAssertEqual(notices.map{RomeDate.string($0.due)},["2027-03-28T16:00:00.000Z","2027-03-28T16:30:00.000Z","2027-03-28T17:00:00.000Z","2027-03-28T17:30:00.000Z"])
        w.actor.name="Mattia";notices=NotificationPlan.make(w,now:now,limit:10000).filter{$0.id.hasPrefix("material-")};XCTAssertEqual(notices.count,1);XCTAssertEqual(notices.first?.due,RomeDate.parse("2027-03-28T17:30:00Z"))
        w.actor.name="Fabiana";XCTAssertFalse(NotificationPlan.make(w,now:now,limit:10000).contains{$0.id.hasPrefix("material-")})
        w.actor.name="Ale";w.practices[0].material_plan=try JSONDecoder().decode(MaterialPlan.self,from:Data(#"{"enabled":true,"recipient":"Ale","dates":["2027-03-29"],"checks":{"2027-03-29":{"answer":"ordered","by":"Ale","at":"2027-03-28T15:30:00Z"}}}"#.utf8))
        XCTAssertFalse(NotificationPlan.make(w,now:now,limit:10000).contains{$0.id.hasPrefix("material-")})
    }
}
