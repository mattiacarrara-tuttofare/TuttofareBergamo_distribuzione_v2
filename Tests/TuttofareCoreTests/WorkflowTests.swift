import XCTest
@testable import TuttofareCore

final class WorkflowTests: XCTestCase {
    func testCompleteRouteKeepsChecksInPlaceAndUsesActualConfirmationActor() throws {
        var material=try XCTUnwrap(PreviewWorkspace().snapshot(for:.mattia).tasks.first)
        material.id="material";material.workflow_key="material_ready";material.assignee="Ale";material.done=0;material.state="ready"
        var schedule=material;schedule.id="schedule";schedule.workflow_key="schedule";schedule.assignee="Fabiana"
        var invoice=material;invoice.id="invoice";invoice.workflow_key="deposit";invoice.done=1;invoice.state="done"
        let before=PracticeJourney.route([schedule,material,invoice]).map(\.id)
        material.done=1;material.state="done";material.confirmed_by="Mattia"
        XCTAssertEqual(before,PracticeJourney.route([schedule,material,invoice]).map(\.id))
        XCTAssertEqual(before,["invoice","material","schedule"])
        XCTAssertEqual(PracticeJourney.confirmation(material),"Completato da Mattia")
        material.confirmed_by=nil
        XCTAssertEqual(PracticeJourney.confirmation(material),"Completato")
        XCTAssertEqual(PracticeJourney.routeTitle(material),"Materiale pronto")
    }
    func testBookingKeepsOnePracticeAndOneSurveyOnRetry() throws {
        var preview = PreviewWorkspace()
        var draft = BookingDraft()
        draft.firstName = "Prova"; draft.lastName = "Cliente"; draft.address = "Via di esempio 1"; draft.request = "Controllo prese"
        let id = try preview.book(draft, as: .fabiana)
        _ = try preview.book(draft, as: .fabiana)
        XCTAssertEqual(preview.data.practices.filter { $0.id == id }.count, 1)
        XCTAssertEqual(preview.data.tasks.filter { $0.practice == id }.count, 1)
        try preview.saveSurvey(practice: id, notes: "Da verificare la serie delle prese", trades: ["Elettrico"], as: .mattia)
        XCTAssertEqual(preview.data.practices.first { $0.id == id }?.assigned_to, "Ale")
        XCTAssertEqual(preview.data.practices.first { $0.id == id }?.first_name, "Prova")
    }
    func testRequiredBookingFieldsAndTechnicianCannotBook() {
        var preview = PreviewWorkspace()
        XCTAssertThrowsError(try preview.book(BookingDraft(), as: .fabiana))
        XCTAssertThrowsError(try preview.book(BookingDraft(), as: .ale))
    }
    func testPreviewRolesDoNotMixCalendarsOrUnassignedPractices() {
        let preview = PreviewWorkspace()
        let office = preview.snapshot(for: .fabiana)
        let tech = preview.snapshot(for: .ale)
        XCTAssertTrue(office.calendar.allSatisfy { $0.scope == "office" })
        XCTAssertTrue(tech.calendar.allSatisfy { $0.scope == "technical" })
        XCTAssertTrue(tech.practices.allSatisfy { $0.surveyor == "Ale" || $0.assigned_to == "Ale" })
        XCTAssertFalse(tech.practices.contains { $0.id == "demo-rossi" })
    }
    func testMessagesStayOnTheirOwnPractice() throws {
        var preview = PreviewWorkspace()
        try preview.addMessage(task: "demo-rossi:survey", text: "Controllare disponibilità della serie", as: .fabiana)
        XCTAssertEqual(preview.data.messages.first?.practice, "demo-rossi")
        XCTAssertEqual(preview.data.messages.first?.task, "demo-rossi:survey")
        XCTAssertTrue(preview.snapshot(for: .ale).messages.isEmpty)
    }
    func testRomeDateParsesFractionalAndNonFractionalUTC() throws {
        let before = try XCTUnwrap(RomeDate.parse("2026-10-25T00:30:00.000Z"))
        let after = try XCTUnwrap(RomeDate.parse("2026-10-25T01:30:00Z"))
        XCTAssertEqual(after.timeIntervalSince(before), 3600)
        XCTAssertEqual(RomeDate.calendar.component(.hour, from: before), 2)
        XCTAssertEqual(RomeDate.calendar.component(.hour, from: after), 2)
    }
    func testWorkspaceRoundTripPreservesAllCollections() throws {
        let preview = PreviewWorkspace().snapshot(for: .mattia)
        let data = try JSONEncoder().encode(preview)
        let decoded = try JSONDecoder().decode(Workspace.self, from: data)
        XCTAssertEqual(decoded.practices.count, 3)
        XCTAssertEqual(decoded.tasks.count, 3)
        XCTAssertEqual(decoded.actor.name, "Mattia")
    }
    func testAgendaUsesExpectedOwnerColorsAndGrayForSpecialConditions() {
        let events = Agenda.events(in: PreviewWorkspace().snapshot(for: .mattia))
        XCTAssertEqual(events.first { $0.id == "survey-demo-rossi" }?.colorHex, "CF132B")
        XCTAssertEqual(events.first { $0.id == "survey-demo-riva" }?.colorHex, "E5B323")
        XCTAssertEqual(events.first { $0.id == "calendar-preview-tech" }?.colorHex, "827D77")
    }
}
