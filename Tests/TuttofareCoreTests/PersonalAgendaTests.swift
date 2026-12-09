import XCTest
@testable import TuttofareCore
final class PersonalAgendaTests:XCTestCase {
 func item(_ id:String,_ due:String?=nil,_ remind:String?=nil,_ done:String?=nil)->PersonalTodo {PersonalTodo(id:id,title:id,notes:"",created:"2026-11-16T10:00:00Z",updated:"",due_on:due,remind_at:remind,done_at:done,version:0)}
 func testRomeDayAndReminderWithoutDueDate(){let now=RomeDate.parse("2026-11-16T23:30:00Z")!;XCTAssertEqual(PersonalAgenda.section(item("a","2026-11-16"),now:now),.overdue);XCTAssertEqual(PersonalAgenda.section(item("a",nil,"2026-11-17T12:00:00Z"),now:now),.today);XCTAssertEqual(PersonalAgenda.section(item("a"),now:now),.undated)}
 func testCompletedOverridesDateAndOrderingIsStable(){let now=RomeDate.parse("2026-11-16T10:00:00Z")!;XCTAssertEqual(PersonalAgenda.section(item("a","2026-11-01",nil,"2026-11-15T08:00:00Z"),now:now),.completed);XCTAssertEqual(PersonalAgenda.ordered([item("b","2026-11-17"),item("a","2026-11-16"),item("c")]).map(\.id),["a","b","c"])}
}
