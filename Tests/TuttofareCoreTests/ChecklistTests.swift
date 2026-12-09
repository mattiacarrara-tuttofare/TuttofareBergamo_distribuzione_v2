import XCTest
@testable import TuttofareCore

final class ChecklistTests:XCTestCase {
    private func item(_ key:String,person:String="Ale",practice:String="one",wait:WorkTask?=nil,state:String?=nil)->WorkTask {
        WorkTask(id:practice+":"+key,practice:practice,title:key,assignee:person,due:nil,done:0,cancelled:0,result:"",workflow_key:key,phase:"technical",
                 dependencies:wait.map{[$0.workflow_key!]} ?? [],blocked_reason:"",state:state ?? (wait == nil ? "ready":"waiting"),
                 waits:wait.map{[WorkTask.Wait(id:$0.id,title:$0.title,assignee:$0.assignee)]} ?? [],overdue:false)
    }
    func testAutomaticChecksOnlyUseReadyStateAndPreserveRoles() {
        let first=item("material_list"), waiting=item("supplier_request",wait:first)
        XCTAssertTrue(ChecklistPlan.canCompleteNow(first,as:.ale))
        XCTAssertFalse(ChecklistPlan.canCompleteNow(waiting,as:.ale))
        XCTAssertFalse(ChecklistPlan.canCompleteNow(first,as:.fabiana))
        XCTAssertTrue(ChecklistPlan.canCompleteNow(first,as:.mattia))
        XCTAssertFalse(ChecklistPlan.canCompleteNow(item("schedule"),as:.mattia))
        var done=first;done.done=1
        XCTAssertFalse(ChecklistPlan.canCompleteNow(done,as:.mattia))
    }
    func testOrderIsTopologicalEvenWhenInputIsReversed() {
        let first=item("feasibility"), second=item("material_list",wait:first), third=item("supplier_request",wait:second)
        let tasks=[third,second,first]
        XCTAssertEqual(ChecklistPlan.orderedSelection(Set(tasks.map(\.id)),tasks:tasks,as:.ale).map(\.id),[first.id,second.id,third.id])
        XCTAssertTrue(ChecklistPlan.canSelect(third,selected:[first.id,second.id],tasks:tasks,as:.ale))
    }
    func testUntickingPrerequisiteDropsDependentMarksButKeepsIndependentOne() {
        let first=item("feasibility"), second=item("material_list",wait:first), third=item("supplier_request",wait:second), independent=item("equipment")
        XCTAssertEqual(ChecklistPlan.validSelection([second.id,third.id,independent.id],tasks:[first,second,third,independent],as:.ale),[independent.id])
    }
    func testStaffCanOnlyMarkOwnTasksOwnerCanReviewAll() {
        let task=item("deposit",person:"Fabiana")
        XCTAssertFalse(ChecklistPlan.canSelect(task,selected:[],tasks:[task],as:.ale))
        XCTAssertTrue(ChecklistPlan.canSelect(task,selected:[],tasks:[task],as:.fabiana))
        XCTAssertTrue(ChecklistPlan.canSelect(task,selected:[],tasks:[task],as:.mattia))
    }
    func testReadyTechnicianTaskDoesNotRequireOfficeTasksToBeVisible() {
        var task=item("material_ready")
        task.dependencies=["material_order"]
        XCTAssertTrue(ChecklistPlan.canSelect(task,selected:[],tasks:[task],as:.ale))
    }
    func testBlockedPlannedCancelledAndDoneTasksCannotBeMarked() {
        let base=item("equipment")
        var blocked=base;blocked.blocked_reason="Manca la scala"
        var done=base;done.done=1
        var cancelled=base;cancelled.cancelled=1
        let planned=item("followup",person:"Fabiana",state:"planned")
        for task in [blocked,done,cancelled,planned] {XCTAssertFalse(ChecklistPlan.canSelect(task,selected:[],tasks:[task],as:.mattia))}
    }
    func testMissingHiddenAndCrossPracticeWaitsAreNotBypassed() {
        let first=item("feasibility"), second=item("material_list",wait:first)
        XCTAssertFalse(ChecklistPlan.canSelect(second,selected:[first.id],tasks:[second],as:.ale))
        var wrongPractice=first;wrongPractice.practice="two"
        XCTAssertFalse(ChecklistPlan.canSelect(second,selected:[first.id],tasks:[wrongPractice,second],as:.ale))
    }
    func testDedicatedActionsAndUnknownFutureActionsStayOutsideChecklist() {
        for key in ["survey","quote_send","schedule","run_work","close_review","new_action"] {
            let task=item(key)
            XCTAssertFalse(ChecklistPlan.canSelect(task,selected:[],tasks:[task],as:.mattia))
        }
    }
    func testOriginalQuotePrecedesSignatureInOfficeCard(){
        let original=item("quote_file",person:"Fabiana"),signed=item("signed_quote",person:"Fabiana")
        XCTAssertEqual(ChecklistPlan.ordered([signed,original]).map(\.workflow_key),["quote_file","signed_quote"])
    }

}
