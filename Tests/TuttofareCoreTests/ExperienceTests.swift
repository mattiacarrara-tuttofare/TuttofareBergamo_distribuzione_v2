import XCTest
@testable import TuttofareCore

final class ExperienceTests:XCTestCase {
    func testSearchFindsAccentWordsPhoneAndNeverOtherSnapshot() {
        var w=PreviewWorkspace().snapshot(for:.mattia)
        w.practices[0].client="Niccolò Bianchi";w.practices[0].phone="+39 333 123 4567";w.practices[0].address="Via Roma, Bergamo"
        XCTAssertTrue(WorkspaceSearch.find("niccolo roma",in:w).contains{$0.target==w.practices[0].id})
        XCTAssertTrue(WorkspaceSearch.find("3331234567",in:w).contains{$0.target==w.practices[0].id})
        let privateID=w.practices[0].id
        w.practices.removeFirst();w.tasks.removeAll();w.messages.removeAll();w.photos.removeAll();w.documents.removeAll()
        XCTAssertFalse(WorkspaceSearch.find("niccolo",in:w).contains{$0.target==privateID})
        XCTAssertTrue(WorkspaceSearch.find(" ",in:w).isEmpty)
    }
    func testCancelledTaskNeverAppearsAndMatchingConversationFindsTask() {
        var w=PreviewWorkspace().snapshot(for:.mattia);let t=w.tasks[0]
        w.messages=[Message(id:"m",practice:t.practice,task:t.id,author:"Ale",text:"Offerta Acme da verificare",created:"")]
        XCTAssertTrue(WorkspaceSearch.find("acme",in:w).contains{$0.target==t.id})
        w.tasks[0].cancelled=1
        XCTAssertFalse(WorkspaceSearch.find("acme",in:w).contains{$0.target==t.id})
    }
    func testJourneyDoesNotClaimRejectedWorkIsCompleted() {
        var w=PreviewWorkspace().snapshot(for:.mattia);var p=w.practices[0];p.status="rejected"
        let stages=PracticeJourney.stages(p,tasks:w.tasks)
        XCTAssertEqual(stages[2].state,"stopped");XCTAssertEqual(stages[3].state,"future")
        p.intake_type="confirmed";p.status="working"
        XCTAssertEqual(PracticeJourney.stages(p,tasks:[]).map(\.title),["Preparazione","Intervento","Documenti e saldo"])
        p.status="closed"
        XCTAssertTrue(PracticeJourney.stages(p,tasks:[]).allSatisfy{$0.state=="done"})
        w.tasks=[]
    }
}
