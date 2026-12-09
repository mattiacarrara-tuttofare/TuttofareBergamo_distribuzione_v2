import Foundation

public struct BookingDraft: Sendable {
    public var id = UUID().uuidString
    public var firstName = ""
    public var lastName = ""
    public var address = ""
    public var phone = ""
    public var contactName = ""
    public var contactPhone = ""
    public var request = ""
    public var notes = ""
    public var surveyor: Person = .mattia
    public var date = Date()
    public var minutes = 60
    public var allDay = false
    public var special = ""
    public var customerID:String? = nil
    public var intakeType="quote"
    public var trades:[String]=[]
    public init() {}
    public func validate() throws {
        for (label, value, max) in [("Nome", firstName, 80), ("Cognome", lastName, 80), ("Indirizzo", address, 300), ("Lavoro richiesto", request, 180)] {
            if value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { throw PreviewError.validation("Completa il campo “\(label)”.") }
            if value.count > max { throw PreviewError.validation("Il campo “\(label)” è troppo lungo.") }
        }
        guard contactName.count <= 150, contactPhone.count <= 80, phone.count <= 50, notes.count <= 4000, special.count <= 1000 else { throw PreviewError.validation("Accorcia le note o il telefono.") }
        guard surveyor != .fabiana else { throw PreviewError.validation("Il sopralluogo può essere assegnato a Mattia o Ale.") }
        guard (15...44640).contains(minutes), minutes % 15 == 0 else { throw PreviewError.validation("Scegli una durata tra 15 minuti e 31 giorni.") }
    }
}

public enum PreviewError: LocalizedError {
    case validation(String)
    public var errorDescription: String? { if case .validation(let message) = self { return message }; return nil }
}

/// In-memory design rehearsal only. Never used as a production authorization mechanism.
public struct PreviewWorkspace {
    public private(set) var data: Workspace
    public init(now: Date = Date()) {
        let day = RomeDate.calendar.startOfDay(for: now)
        let nine = RomeDate.calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day)!
        let later = RomeDate.calendar.date(byAdding: .day, value: 1, to: nine)!
        func practice(_ id: String, _ first: String, _ last: String, _ request: String, _ street: String, _ surveyor: Person, _ date: Date) -> Practice {
            Practice(id: id, customer_id: "customer-" + id, first_name: first, last_name: last, client: first + " " + last,
                     title: request, phone: "", address: street, categories: [], notes: "", status: "quote",
                     survey_at: RomeDate.string(date), surveyor: surveyor.rawValue, survey_minutes: 60, survey_special: "",
                     survey_notes: "", booking_notes: "Dati inventati per provare la navigazione.", survey_completed_at: nil,
                     appointment: nil, work_minutes: 60, work_special: "", assigned_to: surveyor.rawValue, intake_type: "quote",
                     decision: "pending", quote_sent_at: nil, fiscal_required: 0, preparation: [], created: RomeDate.string(now),
                     updated: RomeDate.string(now), readiness: nil)
        }
        let practices = [
            practice("demo-rossi", "Mario", "Rossi", "Verifica prese della cucina", "Via di esempio 10, Bergamo", .mattia, nine),
            practice("demo-bianchi", "Giulia", "Bianchi", "Sostituzione rubinetto", "Via di esempio 20, Bergamo", .mattia, nine.addingTimeInterval(7200)),
            practice("demo-riva", "Lorenzo", "Riva", "Controllo quadro elettrico", "Via di esempio 30, Bergamo", .ale, later)
        ]
        data = Workspace(actor: Actor(role: "owner", name: "Mattia", userId: "preview-owner"), practices: practices,
                         tasks: practices.map { Self.surveyTask($0) }, customers: practices.map {
                             Customer(id: $0.customer_id!, name: $0.client, first_name: $0.first_name, last_name: $0.last_name, phone: $0.phone, address: $0.address)
                         }, photos: [], messages: [], documents: [], calendar: [
                             CalendarItem(id: "preview-office", scope: "office", title: "Controllo scadenze ufficio", notes: "Esempio riservato a Mattia e Fabi", assignee: "Fabiana", due: RomeDate.string(nine.addingTimeInterval(3600)), duration_minutes: 30, special_notes: "", done: 0),
                             CalendarItem(id: "preview-tech", scope: "technical", title: "Preparazione attrezzatura", notes: "Esempio riservato a Mattia e Ale", assignee: "Ale", due: RomeDate.string(nine.addingTimeInterval(14400)), duration_minutes: 45, special_notes: "Accesso al magazzino da confermare", done: 0)
                         ], reminders: [], logs: [], reports: [], extras: [], observations: [], signatures: [], equipment: [], reservations: [], alerts: [])
    }
    public func snapshot(for person: Person) -> Workspace {
        var result = data
        result.actor = Actor(role: person == .mattia ? "owner" : person == .fabiana ? "office" : "technician", name: person.rawValue, userId: "preview-" + person.rawValue)
        if person == .ale { result.practices = data.practices.filter { $0.assigned_to == "Ale" || $0.surveyor == "Ale" } }
        let ids = Set(result.practices.map(\.id))
        result.tasks = data.tasks.filter { ids.contains($0.practice) && (person != .ale || $0.assignee == "Ale" || $0.assignee == "Mattia") }
        let taskIDs = Set(result.tasks.map(\.id))
        result.customers = data.customers.filter { c in result.practices.contains { $0.customer_id == c.id } }
        result.messages = data.messages.filter { taskIDs.contains($0.task) }
        result.calendar = data.calendar.filter { person == .mattia || $0.scope == person.calendarScope }
        return result
    }
    @discardableResult public mutating func book(_ draft: BookingDraft, as person: Person, now: Date = Date()) throws -> String {
        guard person.canBook else { throw PreviewError.validation("La prenotazione è gestita da Mattia o Fabi.") }
        try draft.validate()
        if data.practices.contains(where: { $0.id == draft.id }) { return draft.id }
        let clean: (String) -> String = { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        let p = Practice(id: draft.id, customer_id: "customer-" + draft.id, first_name: clean(draft.firstName), last_name: clean(draft.lastName),
                         client: clean(draft.firstName) + " " + clean(draft.lastName), title: clean(draft.request), phone: clean(draft.phone),
                         address: clean(draft.address), categories: [], notes: "", status: "quote", survey_at: RomeDate.string(draft.date),
                         surveyor: draft.surveyor.rawValue, survey_minutes: draft.minutes, survey_special: clean(draft.special), survey_notes: "",
                         booking_notes: clean(draft.notes), survey_completed_at: nil, appointment: nil, work_minutes: 60, work_special: "",
                         assigned_to: draft.surveyor.rawValue, intake_type: "quote", decision: "pending", quote_sent_at: nil, fiscal_required: 0,
                         preparation: [], created: RomeDate.string(now), updated: RomeDate.string(now), readiness: nil)
        data.practices.insert(p, at: 0)
        data.customers.append(Customer(id: p.customer_id!, name: p.client, first_name: p.first_name, last_name: p.last_name, phone: p.phone, address: p.address))
        data.tasks.append(Self.surveyTask(p))
        return p.id
    }
    public mutating func saveSurvey(practice id: String, notes: String, trades: [String], as person: Person) throws {
        guard let index = data.practices.firstIndex(where: { $0.id == id }) else { throw PreviewError.validation("Pratica non trovata.") }
        let p = data.practices[index]
        guard person == .mattia || (person == .ale && p.surveyor == "Ale") else { throw PreviewError.validation("Compila il sopralluogo chi lo effettua.") }
        guard notes.count <= 10000, trades.allSatisfy({ ServiceCatalog.values.contains($0) }) else { throw PreviewError.validation("Controlla le note e i settori.") }
        data.practices[index].survey_notes = notes
        data.practices[index].categories = trades
        data.practices[index].assigned_to = trades.contains("Elettrico") ? "Ale" : "Mattia"
    }
    public mutating func addMessage(task id: String, text: String, as person: Person, now: Date = Date()) throws {
        guard let task = snapshot(for: person).tasks.first(where: { $0.id == id }), person != .ale || task.assignee == "Ale" else { throw PreviewError.validation("Non puoi rispondere a questo incarico.") }
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 10000 else { throw PreviewError.validation("Scrivi una risposta entro 10.000 caratteri.") }
        data.messages.append(Message(id: UUID().uuidString, practice: task.practice, task: task.id, author: person.rawValue, text: text, created: RomeDate.string(now)))
    }
    public mutating func showAgendaExample(now:Date=Date()) {
        let titles=["Confermare il ritiro al fornitore","Preparare il bonifico","Richiamare il cliente Rossi","Controllare le scadenze"]
        data.todos=titles.enumerated().map { i,title in
            let date=RomeDate.calendar.date(byAdding:.day,value:i==0 ? -1:i==1 ? 0:2,to:now)!
            return PersonalTodo(id:"agenda-example-\(i)",title:title,notes:"Esempio: nessun dato reale",created:RomeDate.string(now),updated:RomeDate.string(now),due_on:i==3 ? nil:PersonalAgenda.day(date),remind_at:nil,done_at:nil,version:1)
        }
    }
    public mutating func showPreparationExample() {
        var p=data.practices[0];p.status="organize";p.decision="accepted";p.survey_completed_at=p.created;p.categories=["Elettrico"];p.assigned_to="Ale"
        p.work_scope=WorkScope(source:nil,items:[ScopeItem(id:"example-one",title:"Sostituzione delle prese della cucina",done:false),ScopeItem(id:"example-two",title:"Sistemazione del lampadario",done:false)],confirmed_by:"Fabiana",confirmed_at:p.created)
        data.practices[0]=p;data.tasks.removeAll{$0.practice==p.id}
        for (key,title,done) in [("signed_quote","Preventivo firmato allegato",1),("deposit","Fattura di acconto 50% inviata",1),("deposit_paid","Acconto del 50% ricevuto",0),("material_order","Materiale ordinato",0),("schedule","Fissa l’intervento",0),("scope_confirm","Elenco dei lavori controllato",1)] {
            data.tasks.append(WorkTask(id:p.id+key,practice:p.id,title:title,assignee:"Fabiana",due:p.survey_at,done:done,cancelled:0,result:"",workflow_key:key,phase:"preparation",dependencies:[],blocked_reason:"",state:done==1 ? "done":"ready",waits:[],overdue:false))
        }
        data.tasks.append(WorkTask(id:p.id+"material_ready",practice:p.id,title:"Materiale disponibile",assignee:"Ale",due:p.survey_at,done:0,cancelled:0,result:"",workflow_key:"material_ready",phase:"preparation",dependencies:[],blocked_reason:"",state:"waiting",waits:[],overdue:false))
    }
    private static func surveyTask(_ p: Practice) -> WorkTask {
        WorkTask(id: p.id + ":survey", practice: p.id, title: "Compila il sopralluogo: rilievi, foto e dubbi", assignee: p.surveyor,
                 due: p.survey_at, done: 0, cancelled: 0, result: "", workflow_key: "survey", phase: "survey", dependencies: [],
                 blocked_reason: "", state: "ready", waits: [], overdue: false)
    }
}

public extension PreviewWorkspace {
    mutating func showOrganizationExample() {
        guard !data.practices.isEmpty else{return}
        data.practices[0].status="waiting";data.practices[0].decision="pending";data.practices[0].survey_completed_at=RomeDate.string(Date().addingTimeInterval(-4*86400));data.practices[0].quote_sent_at=RomeDate.string(Date().addingTimeInterval(-3*86400))
        data.practices[0].contact_name="Custode · esempio";data.practices[0].contact_phone="+39 000 000 0000";data.practices[0].booking_notes="Avvisare prima. Entrare dal portone e girare a destra."
        if data.practices.count>1 {data.practices[1].status="organize";data.practices[1].decision="accepted"}
    }
}
