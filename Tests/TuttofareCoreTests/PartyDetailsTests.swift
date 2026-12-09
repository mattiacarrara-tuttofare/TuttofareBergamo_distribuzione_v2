import XCTest
@testable import TuttofareCore

final class PartyDetailsTests:XCTestCase {
    func testExistingEmptyFiscalRecordDecodesAsEditablePrivateDraft() throws {
        let party=try JSONDecoder().decode(PartyDetails.self,from:Data("{}".utf8))
        XCTAssertEqual(party.kind,"private");XCTAssertFalse(party.complete);XCTAssertEqual(party.tax_code,"")
    }
    func testPrivateAndCompanyRecordsRemainSeparateAndRoundTrip() throws {
        var tenant=PartyDetails();tenant.first_name="Mario";tenant.last_name="Inquilino";tenant.address="Via A";tenant.tax_code="RSSMRA80A01H501U"
        var owner=tenant;owner.first_name="Anna";owner.last_name="Proprietaria";owner.tax_code="BNNNNA80A41H501U"
        XCTAssertTrue(owner.complete);XCTAssertEqual(tenant.last_name,"Inquilino")
        var company=PartyDetails();company.kind="company";company.company_name="Azienda prova";company.address="Via B";company.vat_number="01234567890";company.sdi="ABC1234";company.pec="prova@example.test"
        XCTAssertTrue(company.complete);XCTAssertEqual(company.fullName,"Azienda prova")
        XCTAssertEqual(try JSONDecoder().decode(PartyDetails.self,from:JSONEncoder().encode(company)),company)
    }
    func testFabiDisplayDoesNotChangeAuthenticationOrRoleIdentity() {
        XCTAssertEqual(Person.fabiana.displayName,"Fabi");XCTAssertEqual(Person.fabiana.rawValue,"Fabiana")
        XCTAssertTrue(Person.fabiana.canBook);XCTAssertEqual(Person.label("Ale"),"Ale")
    }
    func testOldCalendarPreferencesGetPurpleWithoutLosingCustomColors() throws {
        let json=#"{"view":"Settimana","start_hour":7,"end_hour":20,"weekend":true,"mattia":"CC0022","ale":"E5B323","special":"827D77"}"#
        var p=try JSONDecoder().decode(CalendarPreferences.self,from:Data(json.utf8))
        XCTAssertEqual(p.fabiColor,"7951B0");XCTAssertEqual(p.mattia,"CC0022")
        p.fabiColor="8844CC";let copy=try JSONDecoder().decode(CalendarPreferences.self,from:JSONEncoder().encode(p));XCTAssertEqual(copy.fabiColor,"8844CC")
    }
}
