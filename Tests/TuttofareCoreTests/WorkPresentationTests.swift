import XCTest
@testable import TuttofareCore

final class WorkPresentationTests: XCTestCase {
    func testClientIdentityPreservesCompoundSurnameAndSeparatesArchivedWork() {
        var p=workspace().practices[0]
        p.last_name=" De Santis ";p.first_name="Maria Luisa"
        XCTAssertEqual(p.surnameFirst,"De Santis Maria Luisa")
        XCTAssertEqual(p.directoryGroup,"Preventivi")
        p.status="scheduled";XCTAssertEqual(p.directoryGroup,"Lavori")
        p.status="closed";XCTAssertEqual(p.directoryGroup,"Archivio")
        p.status="rejected";XCTAssertEqual(p.directoryGroup,"Archivio")
        p.first_name="";p.last_name="";p.client="Condominio Test";XCTAssertEqual(p.surnameFirst,"Condominio Test")
    }
    func testClientStatusAlwaysDistinguishesQuoteAcceptedAndArchive() {
        var p=workspace().practices[0]
        for status in ["quote","waiting"] { p.status=status; XCTAssertEqual(p.workKindLabel,"Preventivo"); XCTAssertEqual(p.workKindColorHex,"BB1730") }
        for status in ["organize","scheduled","working","documents"] { p.status=status; XCTAssertEqual(p.workKindLabel,"Lavoro accettato"); XCTAssertEqual(p.workKindColorHex,"18704A") }
        p.status="closed";XCTAssertEqual(p.workKindLabel,"Lavoro concluso")
        p.status="rejected";XCTAssertEqual(p.workKindLabel,"Preventivo non accettato")
        XCTAssertEqual(p.workKindColorHex,"666870")
    }
    func testFourPhasesKeepPendingPreviousWorkVisibleAndCountEveryVisibleCheck() {
        var p=workspace().practices[0]; p.status="working"
        let rows=[task("feasibility",p:p,person:.ale),task("supplier_quote",p:p,person:.ale),task("owner_check",p:p,person:.fabiana),task("quote_prepare",p:p,person:.mattia)]
        XCTAssertEqual(PracticeJourney.remaining(rows),3)
        XCTAssertTrue(PracticeJourney.visible(rows).allSatisfy{PracticeJourney.phase($0)==1})
        XCTAssertEqual(ClientAgenda.phase(p),2)
        XCTAssertEqual(PracticeJourney.phase(task("signed_quote",p:p,person:.fabiana)),2)
        XCTAssertEqual(PracticeJourney.phase(task("balance_paid",p:p,person:.fabiana)),3)
        p.status="documents";p.balance_invoice_at="2026-11-18T15:00:00Z"
        XCTAssertEqual(p.stageLabel,"Lavoro finito · Da incassare")
        p.balance_paid_at="2026-11-19T15:00:00Z"
        XCTAssertEqual(p.stageLabel,"Saldo incassato · Da chiudere")
    }
    private func workspace() -> Workspace { PreviewWorkspace().snapshot(for: .mattia) }
    private func task(_ key: String, p: Practice, person: Person, state: String = "ready", done: Int = 0) -> WorkTask {
        WorkTask(id: p.id + key, practice: p.id, title: key, assignee: person.rawValue, due: nil, done: done, cancelled: 0, result: "", workflow_key: key, phase: "technical", dependencies: [], blocked_reason: "", state: state, waits: [], overdue: false)
    }
    func testHomeQueuesHaveDifferentRolesAndIgnoreClosedAndCancelledWork() {
        var w = workspace(); let p = w.practices[0]
        w.tasks = [task("quote_send", p: p, person: .fabiana), task("material_ready", p: p, person: .ale), task("quote_prepare", p: p, person: .mattia)]
        XCTAssertEqual(HomeLane.quotes.count(in: w, as: .fabiana), 1)
        XCTAssertEqual(HomeLane.quotes.count(in: w, as: .ale), 0)
        XCTAssertEqual(HomeLane.materials.count(in: w, as: .ale), 1)
        w.tasks[0].cancelled = 1
        XCTAssertEqual(HomeLane.quotes.count(in: w, as: .fabiana), 0)
        w.practices[0].status = "closed"
        XCTAssertEqual(HomeLane.decisions.count(in: w, as: .mattia), 0)
    }
    func testBlockedCountIsPracticesNotTasksAndExtrasOnlyBelongToOwnerQueue() {
        var w = workspace(); let p = w.practices[0]
        w.tasks = [task("material_list", p: p, person: .ale, state: "blocked"), task("equipment", p: p, person: .ale, state: "blocked")]
        w.extras = [Extra(id: "extra", practice: p.id, author: "Ale", description: "Prova", status: "pending", decision_note: "", version: 1, can_complete: false)]
        XCTAssertEqual(HomeLane.blocked.count(in: w, as: .mattia), 1)
        XCTAssertEqual(HomeLane.decisions.count(in: w, as: .mattia), 1)
        XCTAssertEqual(HomeLane.decisions.count(in: w, as: .fabiana), 0)
    }
    func testSurveyStartsFromExistingPracticeAndOnlyAssignedTechnicianCanVisit() {
        var w = workspace(); var p = w.practices[0]
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .mattia).action, .field)
        XCTAssertNil(PracticeGuide.next(p, in: w, as: .fabiana).action)
        XCTAssertFalse(PracticeGuide.canVisit(p, as: .ale))
        p.surveyor = "Ale"; p.survey_notes = "Prese da verificare"; p.categories = ["Elettrico"]
        w.practices[0] = p
        XCTAssertTrue(PracticeGuide.canVisit(p, as: .ale))
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .ale).action, .workflow("complete_survey"))
        p.survey_notes = "  \n "
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .ale).action, .field)
    }
    func testConfirmedJobNeverReturnsToSurveyEvenWithoutSurveyTimestamp() {
        var w = workspace(); var p = w.practices[0]
        p.intake_type = "confirmed"; p.status = "organize"; p.decision = "accepted"; w.tasks = []
        XCTAssertFalse(PracticeGuide.needsSurvey(p))
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .fabiana).action, .workflow("schedule_work"))
    }
    func testWaitingTasksAreNeverOfferedAsExecutable() {
        var w = workspace(); var p = w.practices[0]; p.survey_completed_at = p.created
        w.tasks = [task("material_list", p: p, person: .ale, state: "waiting")]
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .ale).action, .tasks)
        w.tasks[0].state = "ready"
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .ale).action, .task(w.tasks[0].id))
    }
    func testQuoteResponseAndSendingRemainOfficeActions() {
        var w = workspace(); var p = w.practices[0]; p.survey_completed_at = p.created
        w.tasks = [task("quote_send", p: p, person: .fabiana)]
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .fabiana).action, .workflow("quote_sent"))
        XCTAssertNil(PracticeGuide.next(p, in: w, as: .ale).action)
        p.status = "waiting"
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .fabiana).action, .response)
        XCTAssertNil(PracticeGuide.next(p, in: w, as: .ale).action)
    }
    func testWorkStartNeedsAppointmentReadinessAndCorrectTechnician() {
        var w = workspace(); var p = w.practices[0]; p.status = "scheduled"; p.assigned_to = "Ale"; p.survey_completed_at = p.created; p.appointment = p.created
        p.readiness = Readiness(label: "Pronto", ready: true, blockers: [])
        w.tasks = []
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .ale).action, .workflow("report"))
        XCTAssertNil(PracticeGuide.next(p, in: w, as: .fabiana).action)
        p.readiness?.ready = false
        XCTAssertNotEqual(PracticeGuide.next(p, in: w, as: .ale).action, .workflow("report"))
    }
    func testPendingExtrasBlockSuggestedReportAndKeepExistingWorkVisible() {
        var w = workspace(); var p = w.practices[0]; p.status = "working"; p.survey_completed_at = p.created
        w.extras = [Extra(id: "extra", practice: p.id, author: "Mattia", description: "Altro lavoro", status: "pending", decision_note: "", version: 1, can_complete: false)]
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .mattia).action, .activity)
        w.extras[0].status = "done"
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .mattia).action, .workflow("report"))
    }
    func testClosureKeepsEquipmentGuardWithOptionalSignature() {
        var w = workspace(); var p = w.practices[0]; p.status = "documents"; p.survey_completed_at = p.created; w.tasks = []
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .fabiana).action, .workflow("close"))
        w.logs = [WorkLog(id: "log", practice: p.id, person: "Mattia", kind: "time", work_date: "2026-11-14", minutes: 60, item: "", quantity: 1, unit: "", unit_cost_cents: nil, notes: "", voided: 0, can_edit: true)]
        w.reservations = [Reservation(id: "r", equipment: "ladder", practice: p.id, assignee: "Mattia", starts: p.created, ends: p.created, status: "out", return_note: "", version: 1)]
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .fabiana).action, .equipment)
        w.reservations[0].status = "returned"
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .fabiana).action, .workflow("close"))
        w.reports = [Report(id: "report", practice: p.id, outcome: "completed", notes: "Finito", materials: "", returnDate: nil, created: p.created)]
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .mattia).action, .workflow("close"))
        w.signatures = [Signature(id: "sign", practice: p.id, report: "report", signer: "", digest: "test", author: "Mattia", created: p.created, waiver: "Cliente di prova")]
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .fabiana).action, .workflow("close"))
        w.tasks = [task("balance_invoice", p: p, person: .fabiana, state: "waiting")]
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .fabiana).action, .tasks)
    }
    func testArchivedPracticeHasNoMainActionOrVisitMode() {
        let w = workspace(); var p = w.practices[0]
        for status in ["closed", "rejected"] {
            p.status = status
            for person in Person.allCases { XCTAssertNil(PracticeGuide.next(p, in: w, as: person).action); XCTAssertFalse(PracticeGuide.canVisit(p, as: person)) }
        }
    }
    func testBlockedSurveyStaysBlockedEvenWithCompletedDraft() {
        var w = workspace(); var p = w.practices[0]
        p.survey_notes = "Rilievi completi"; p.categories = ["Idraulico"]
        w.tasks = [task("survey", p: p, person: .mattia, state: "blocked")]
        w.tasks[0].blocked_reason = "Accesso al locale da confermare"
        XCTAssertEqual(PracticeGuide.next(p, in: w, as: .mattia).action, .task(w.tasks[0].id))
    }
    func testHoursAreOptionalAndConformityRequiresOwnerAndDocument() {
        var w=workspace();var p=w.practices[0];p.status="documents";p.survey_completed_at=p.created
        w.practices[0]=p;w.reports=[];w.logs=[]
        let records=task("records",p:p,person:.ale)
        w.tasks=[records]
        XCTAssertFalse(ChecklistPlan.canCompleteNow(records,as:.ale))
        XCTAssertNil(ChecklistPlan.missingRequirement(records,in:w))
        let conformity=task("conformity",p:p,person:.ale)
        XCTAssertNotNil(ChecklistPlan.missingRequirement(conformity,in:w))
        w.practices[0].owner_verified_at=p.created
        XCTAssertNotNil(ChecklistPlan.missingRequirement(conformity,in:w))
        w.documents=[Document(id:"pdf",practice:p.id,task:conformity.id,category:"reference",filename:"Dichiarazione.pdf",mime:"application/pdf",size:100,author:"Ale",created:p.created)]
        XCTAssertNil(ChecklistPlan.missingRequirement(conformity,in:w))
        w.tasks=[]
        XCTAssertNil(PracticeGuide.next(p,in:w,as:.ale).action)
        XCTAssertEqual(PracticeGuide.next(p,in:w,as:.ale).title,"La tua parte è completata")
    }
    func testFollowupHasPriorityAndWorkflowChecksHaveStableOrder() {
        var w=workspace();var p=w.practices[0];p.status="waiting";p.survey_completed_at=p.created
        w.tasks=[task("followup",p:p,person:.fabiana)]
        XCTAssertEqual(PracticeGuide.next(p,in:w,as:.fabiana).action,.task(w.tasks[0].id))
        XCTAssertNil(PracticeGuide.next(p,in:w,as:.ale).action)
        let late=task("equipment",p:p,person:.ale),early=task("material_list",p:p,person:.ale)
        XCTAssertEqual(ChecklistPlan.ordered([late,early]).map(\.workflow_key),["material_list","equipment"])
        for key in ["trade_tinteggiatura","trade_fotovoltaico","trade_coordinamento","trade_manutenzione"] { XCTAssertTrue(ChecklistPlan.canCompleteNow(task(key,p:p,person:.mattia),as:.mattia)) }
    }
    func testContactLinksUsePhoneAndEncodeAddressAsOneQueryValue() {
        XCTAssertEqual(ClientContact.phoneURL("+39 035 123456")?.absoluteString, "tel:+39035123456")
        XCTAssertNil(ClientContact.phoneURL("")); XCTAssertNil(ClientContact.phoneURL("12+34567"))
        let address = "Via A & B, 20 # interno 3"
        let url = ClientContact.directionsURL(address)!
        XCTAssertEqual(url.host, "maps.apple.com")
        XCTAssertEqual(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value, address)
        XCTAssertNil(ClientContact.directionsURL("  "))
    }
}
