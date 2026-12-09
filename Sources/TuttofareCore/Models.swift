import Foundation

public enum Person: String, Codable, CaseIterable, Identifiable, Sendable {
    case mattia = "Mattia", fabiana = "Fabiana", ale = "Ale"
    public var id: String { rawValue }
    public var displayName: String { Self.label(rawValue) }
    public static func label(_ name:String)->String { name.isEmpty ? "Da assegnare" : name == "Fabiana" ? "Fabi" : name }
    public var canBook: Bool { self != .ale }
    public var calendarScope: String { self == .fabiana ? "office" : "technical" }
}

/// The production server remains the authority for access, gates and workflow transitions.
public struct Actor: Codable, Sendable {
    public var role: String
    public var name: String
    public var userId: String
    public var person: Person? { Person(rawValue: name) }
}

public struct Practice: Codable, Identifiable, Sendable {
    public var id: String
    public var customer_id: String?
    public var first_name: String
    public var last_name: String
    public var client: String
    public var title: String
    public var phone: String
    public var contact_name:String? = nil
    public var contact_phone:String? = nil
    public var last_followup_at:String? = nil
    public var last_followup_by:String? = nil
    public var next_followup_at:String? = nil
    public var followup_count:Int? = nil
    public var address: String
    public var categories: [String]
    public var notes: String
    public var status: String
    public var survey_at: String?
    public var surveyor: String
    public var survey_minutes: Int
    public var survey_special: String
    public var survey_notes: String
    public var booking_notes: String
    public var survey_completed_at: String?
    public var survey_cancelled: Bool?
    public var work_cancelled: Bool?
    public var existing_work_at:String? = nil
    public var existing_work_by:String? = nil
    public var appointment: String?
    public var work_minutes: Int
    public var survey_all_day:Bool? = nil
    public var work_all_day:Bool? = nil
    public var work_special: String
    public var assigned_to: String
    public var intake_type: String
    public var decision: String
    public var quote_sent_at: String?
    public var fiscal_required: Int
    public var preparation: [String]
    public var created: String
    public var updated: String
    public var workflow_version: Int? = nil
    public var readiness: Readiness?
    public var work_scope: WorkScope? = nil
    public var material_plan: MaterialPlan? = nil
    public var balance_invoice_at: String? = nil
    public var balance_paid_at: String? = nil
    public var urgent: Bool? = nil
    public var billing_details: PartyDetails? = nil
    public var property_owner: PartyDetails? = nil
    public var owner_matches_billing: Bool? = nil
    public var owner_verified_at: String? = nil
    public var owner_verified_by: String? = nil

    public var surnameFirst: String {
        let parts=[last_name,first_name].map{$0.trimmingCharacters(in:.whitespacesAndNewlines)}.filter{!$0.isEmpty}
        return parts.isEmpty ? client:parts.joined(separator:" ")
    }
    public var directoryGroup: String {
        if ["closed","rejected"].contains(status){return "Archivio"}
        return ["quote","waiting"].contains(status) ? "Preventivi":"Lavori"
    }
    public var workKindLabel: String {
        if status == "closed" { return "Lavoro concluso" }
        if status == "rejected" { return "Preventivo non accettato" }
        return directoryGroup == "Preventivi" ? "Preventivo" : "Lavoro accettato"
    }
    public var workKindColorHex: String {
        directoryGroup == "Archivio" ? "666870" : directoryGroup == "Preventivi" ? "BB1730" : "18704A"
    }
    public var stageLabel: String {
        if status == "documents", balance_invoice_at != nil { return balance_paid_at == nil ? "Lavoro finito · Da incassare":"Saldo incassato · Da chiudere" }
        if status == "quote" && survey_completed_at == nil && intake_type != "confirmed" { return "Sopralluogo da fare" }
        return ["quote": "Da preventivare", "waiting": "Attesa cliente", "organize": "Da organizzare",
                "scheduled": "Lavoro programmato", "working": "Lavoro in corso", "documents": "Documenti e saldo",
                "closed": "Chiuso", "rejected": "Non accettato"][status] ?? status
    }
}

public struct Readiness: Codable, Sendable {
    public var label: String
    public var ready: Bool
    public var blockers: [Blocker]
    public struct Blocker: Codable, Identifiable, Sendable {
        public var id: String
        public var title: String
        public var assignee: String
    }
}

public struct WorkTask: Codable, Identifiable, Sendable {
    public var id: String
    public var practice: String
    public var title: String
    public var assignee: String
    public var due: String?
    public var done: Int
    public var cancelled: Int
    public var result: String
    public var workflow_key: String?
    public var phase: String
    public var dependencies: [String]
    public var blocked_reason: String
    public var state: String
    public var waits: [Wait]
    public var overdue: Bool
    public var confirmed_by: String? = nil
    public var confirmed_at: String? = nil
    public struct Wait: Codable, Sendable {
        public var id: String?
        public var title: String
        public var assignee: String
    }
    public var stateLabel: String {
        ["ready": "Da fare", "waiting": "Aspetta un passaggio", "blocked": "Bloccato",
         "planned": "In programma", "done": "Completato", "stopped": "Annullato"][state] ?? state
    }
}

public struct Customer: Codable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var first_name: String
    public var last_name: String
    public var phone: String
    public var address: String
    public var email:String? = nil
    public var notes:String? = nil
    public var version:Int? = nil
    public var billing: PartyDetails? = nil
}

public struct Photo: Codable, Identifiable, Sendable {
    public var id: String
    public var practice: String
    public var filename: String
    public var mime: String
    public var size: Int
    public var phase: String
    public var created: String
    public var extra: String?
    public var observation: String?
    public var task:String? = nil
    public var reminder:String? = nil
    public var message:String? = nil
}

public struct Message: Codable, Identifiable, Sendable {
    public var id: String
    public var practice: String
    public var task: String
    public var author: String
    public var text: String
    public var created: String
}

public struct Document: Codable, Identifiable, Sendable {
    public var id: String
    public var practice: String?
    public var task: String?
    public var message: String?
    public var reminder: String?
    public var category: String
    public var filename: String
    public var mime: String
    public var size: Int
    public var author: String
    public var extra:String? = nil
    public var observation:String? = nil
    public var created: String
}

public struct Reminder: Codable, Identifiable, Sendable {
    public var id: String
    public var kind: String
    public var category: String
    public var creator_name: String
    public var recipient: String
    public var title: String
    public var notes: String
    public var practice: String?
    public var due_at: String?
    public var due_on:String? = nil
    public var timing:String { due_at != nil ? "time":due_on != nil ? "day":"none" }
    public var sortDate:String {snoozed_until ?? due_at ?? due_on ?? "9999"}
    public var scheduleLabel:String {
        if let d=RomeDate.parse(snoozed_until ?? due_at) {let f=DateFormatter();f.locale=Locale(identifier:"it_IT");f.timeZone=RomeDate.calendar.timeZone;f.dateFormat="d MMM, HH:mm";return (snoozed_until != nil ? "Avviso: ":kind == "quick" ? "Scadenza: ":"")+f.string(from:d)}
        if let day=due_on,let d=RomeDate.parse(day+"T12:00:00+01:00") {let f=DateFormatter();f.locale=Locale(identifier:"it_IT");f.timeZone=RomeDate.calendar.timeZone;f.dateFormat="d MMM yyyy";return "Entro "+f.string(from:d)}
        return "Senza scadenza · fuori dal calendario"
    }
    public var repeat_rule: String
    public var status: String
    public var urgent: Int
    public var blocked_reason: String
    public var duration_minutes: Int
    public var version: Int
    public var can_manage: Bool
    public var can_complete: Bool
    public var lead_minutes:Int? = nil
    public var snoozed_until:String? = nil
}

public struct CalendarItem: Codable, Identifiable, Sendable {
    public var all_day:Bool? = nil
    public var series_id:String? = nil
    public var repeat_days:[Int]? = nil
    public var repeat_until:String? = nil
    public var linked_reminder: String? = nil
    public var id: String
    public var scope: String
    public var title: String
    public var notes: String
    public var assignee: String
    public var due: String
    public var duration_minutes: Int
    public var special_notes: String
    public var done: Int
    public var version:Int? = nil
}

public struct WorkLog: Codable, Identifiable, Sendable {
    public var id: String
    public var practice: String
    public var person: String
    public var kind: String
    public var work_date: String
    public var minutes: Int
    public var item: String
    public var quantity: Double
    public var unit: String
    public var unit_cost_cents: Int?
    public var notes: String
    public var voided: Int
    public var can_edit: Bool
    public var void_reason:String? = nil
}

public struct Report: Codable, Identifiable, Sendable {
    public var id: String
    public var practice: String
    public var outcome: String
    public var notes: String
    public var materials: String
    public var returnDate: String?
    public var created: String
}

public struct Extra: Codable, Identifiable, Sendable {
    public var id: String
    public var practice: String
    public var author: String
    public var description: String
    public var status: String
    public var decision_note: String
    public var version: Int
    public var can_complete: Bool
}

public struct Observation: Codable, Identifiable, Sendable {
    public var id: String
    public var practice: String
    public var author: String
    public var text: String
    public var captured_at: String
    public var created: String
}

public struct Signature: Codable, Identifiable, Sendable {
    public var id: String
    public var practice: String
    public var report: String
    public var signer: String
    public var digest: String
    public var author: String
    public var created: String
    public var waiver:String? = nil
}

public struct Equipment: Codable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var kind: String
    public var reference: String
    public var status: String
    public var version:Int? = nil
}

public struct Reservation: Codable, Identifiable, Sendable {
    public var id: String
    public var equipment: String
    public var practice: String?
    public var assignee: String
    public var starts: String
    public var ends: String
    public var status: String
    public var return_note: String
    public var version: Int
}

public struct Alert: Codable, Identifiable, Sendable {
    public var id: Int
    public var title: String
    public var body: String
    public var link: String
    public var created: String
    public var read_at: String?
}

public struct StalledWork:Codable,Identifiable,Sendable {public var id,practice,title,assignee,since:String}

public struct Workspace: Codable, Sendable {
    public var presence:[WorkPresence]? = nil
    public var withoutPresence:Workspace {var copy=self;copy.presence=nil;return copy}
    public var todos:[PersonalTodo]? = nil
    public var stalled:[StalledWork]? = nil
    public var actor: Actor
    public var practices: [Practice]
    public var tasks: [WorkTask]
    public var customers: [Customer]
    public var photos: [Photo]
    public var messages: [Message]
    public var documents: [Document]
    public var calendar: [CalendarItem]
    public var reminders: [Reminder]
    public var logs: [WorkLog]
    public var reports: [Report]
    public var extras: [Extra]
    public var observations: [Observation]
    public var signatures: [Signature]
    public var equipment: [Equipment]
    public var reservations: [Reservation]
    public var alerts: [Alert]
    public var calendar_preferences:CalendarPreferences? = nil
    public var reminder_history:[ReminderHistory]? = nil
    public var equipment_busy:[EquipmentBusy]? = nil
    public var visits:[Visit]? = nil
}

public struct CalendarPreferences:Codable,Sendable {
    public var view="Settimana"
    public var start_hour=7
    public var end_hour=20
    public var weekend=true
    public var mattia="DB1025"
    public var ale="E5B323"
    public var special="827D77"
    public var fabiana:String? = nil
    public var fabiColor:String { get {fabiana ?? "7951B0"} set {fabiana=newValue} }
    public init() {}
}
public struct ReminderHistory:Codable,Identifiable,Sendable {public var id,reminder,actor,action,occurrence,note,created:String}
public struct EquipmentBusy:Codable,Sendable {public var equipment,starts,ends,status:String}
public struct Visit:Codable,Identifiable,Sendable {public var id,practice,starts,person:String;public var minutes:Int}
public struct InkPoint:Codable,Sendable,Equatable {public var x,y:Double;public init(x:Double,y:Double){self.x=x;self.y=y}}
public struct SignatureCopy:Codable,Sendable {
    public var snapshot:Snapshot
    public var digest:String
    public var canonical:String? = nil
    public struct Snapshot:Codable,Sendable {
        public var client,address,title,practice,report,notes,materials,outcome,report_created,signer,waiver,author,signed_at:String
        public var return_date:String?
        public var strokes:[[InkPoint]]
    }
}

public enum RomeDate {
    public static var calendar: Calendar {
        var result = Calendar(identifier: .gregorian)
        result.timeZone = TimeZone(identifier: "Europe/Rome")!
        result.locale = Locale(identifier: "it_IT")
        result.firstWeekday = 2
        return result
    }
    public static func parse(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: raw) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: raw)
    }
    public static func string(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }
}

public struct AttachmentContext:Codable,Sendable {
    public var practice:String?
    public var task:String?
    public var reminder:String?
    public var extra:String?
    public var observation:String?
    public var message:String?
    public init(practice:String?=nil,task:String?=nil,reminder:String?=nil,extra:String?=nil,observation:String?=nil,message:String?=nil){self.practice=practice;self.task=task;self.reminder=reminder;self.extra=extra;self.observation=observation;self.message=message}
    public var fields:[String:String]{["practice":practice,"task":task,"reminder":reminder,"extra":extra,"observation":observation,"message":message].compactMapValues{$0}}
}

public struct CloudBackupStatus:Codable,Sendable {public var completed_at:String?;public var files:Int?;public var bytes:Int?;public var last_attempt:String?;public var error:String?}

public struct PersonalTodo:Codable,Identifiable,Sendable {
    public var id,title,notes,created,updated:String
    public var due_on,remind_at,done_at:String?
    public var version:Int
}
public struct ConnectedDevice:Codable,Identifiable,Sendable {
    public var id,person,platform,label,created,seen:String
    public var revoked_at:String?
    public var current,active:Bool
}
public struct ProtectionStatus:Codable,Sendable {
    public var checked_at,session:String
    public var backup:CloudBackupStatus?
    public var push_checked_at:String?
    public var push_platforms:[String]
    public var registered:Bool
}

public struct WorkScope: Codable, Sendable {
 public var source: String?
 public var items: [ScopeItem]
 public var confirmed_by: String?
 public var confirmed_at: String?
}
public struct ScopeItem: Codable, Identifiable, Sendable {
 public var id: String
 public var title: String
 public var done: Bool
 public var by: String?
 public var at: String?
}

public struct MaterialPlan:Codable,Sendable {public var dates:[String];public var checks:[String:MaterialAnswer];public var recipient:String;public var enabled:Bool}
public struct MaterialAnswer:Codable,Sendable {public var answer,by,at:String;public var ready:Bool {answer != "missing"}}

public struct TurnSession:Codable,Sendable {public var active:Bool;public var token:String?;public var expires_at:String?}
public struct WorkPresence:Codable,Identifiable,Sendable {
 public var id,name,state:String;public var active,fresh:Bool;public var practice,started_at,expires_at,captured_at:String?;public var latitude,longitude,accuracy:Double?
 public func isCurrent(_ now:Date=Date())->Bool {guard active,fresh,let end=RomeDate.parse(expires_at),end>now,let captured=RomeDate.parse(captured_at),now.timeIntervalSince(captured)>=(-30),now.timeIntervalSince(captured)<300,latitude != nil,longitude != nil else{return false};return true}
 public var label:String {["off":"Condivisione non attiva","working":"In turno","travel":"In viaggio","onsite":"Dal cliente","finished":"Intervento terminato"][state] ?? state}
}
