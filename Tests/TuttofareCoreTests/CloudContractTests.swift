import XCTest
@testable import TuttofareCore

final class CloudContractTests: XCTestCase {
    func testFileSnapshotPreservesTaskPhotoAndOfficePrivacy() throws {
        let url=try XCTUnwrap(Bundle.module.url(forResource:"cloud-files-snapshot",withExtension:"json"))
        let workspace=try JSONDecoder().decode(Workspace.self,from:Data(contentsOf:url))
        XCTAssertEqual(workspace.actor.name,"Ale")
        XCTAssertEqual(workspace.photos.count,1)
        let photo=try XCTUnwrap(workspace.photos.first)
        XCTAssertTrue(workspace.tasks.contains{$0.id==photo.task&&$0.practice==photo.practice})
        XCTAssertEqual(workspace.documents.count,1)
        XCTAssertFalse(workspace.documents.contains{$0.category=="office"})
        XCTAssertEqual(photo.phase,"survey")
    }
    func testCompletedCloudWorkflowDecodesWithoutLosingRelationships() throws {
        let url=try XCTUnwrap(Bundle.module.url(forResource:"cloud-workflow-snapshot",withExtension:"json"))
        let workspace=try JSONDecoder().decode(Workspace.self,from:Data(contentsOf:url))
        let closed=try XCTUnwrap(workspace.practices.first{$0.last_name=="Flusso completo"})
        XCTAssertEqual(closed.status,"closed")
        XCTAssertEqual(workspace.reports.filter{$0.practice==closed.id}.count,2)
        XCTAssertTrue(workspace.tasks.filter{$0.practice==closed.id&&$0.cancelled==0}.allSatisfy{$0.done==1})
        XCTAssertEqual(workspace.tasks.first{$0.practice==closed.id&&$0.workflow_key=="followup"}?.state,"stopped")
        XCTAssertEqual(closed.readiness?.label,"Pratica archiviata")
    }
    func testActualPostgresSnapshotMatchesNativeModels() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource: "cloud-pilot-snapshot", withExtension: "json"))
        let workspace = try JSONDecoder().decode(Workspace.self, from: Data(contentsOf: url))
        XCTAssertEqual(workspace.actor.name, "Mattia")
        XCTAssertEqual(workspace.practices.count, 2)
        XCTAssertEqual(workspace.tasks.count, 2)
        XCTAssertEqual(workspace.messages.count, 2)
        let edited = try XCTUnwrap(workspace.practices.first { $0.last_name == "Due" })
        XCTAssertEqual(edited.workflow_version, 1)
        XCTAssertNotNil(RomeDate.parse(edited.survey_at))
        XCTAssertTrue(workspace.messages.allSatisfy { $0.practice == edited.id })
    }
}
