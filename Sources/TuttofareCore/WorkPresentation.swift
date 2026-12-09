import Foundation

/// Presentation of the already-authorized snapshot. Saving always uses the existing server gates.
public enum HomeLane: String, CaseIterable, Identifiable, Sendable {
    case decisions, blocked, quotes, followups, checks, materials
    public var id: String { rawValue }
    public static func lanes(for person: Person) -> [Self] {
        switch person { case .mattia: [.decisions, .blocked]; case .fabiana: [.quotes, .followups]; case .ale: [.checks, .materials] }
    }
    public var title: String {
        switch self { case .decisions: "Da decidere"; case .blocked: "Lavori bloccati"; case .quotes: "Preventivi"; case .followups: "Solleciti"; case .checks: "Verifiche"; case .materials: "Materiali" }
    }
    public var symbol: String {
        switch self { case .decisions: "hand.raised.fingers.spread"; case .blocked: "exclamationmark.circle"; case .quotes: "doc.text"; case .followups: "clock.arrow.circlepath"; case .checks: "checklist"; case .materials: "shippingbox" }
    }
    public func tasks(in workspace: Workspace, as person: Person) -> [WorkTask] {
        guard Self.lanes(for: person).contains(self) else { return [] }
        let visible = Set(workspace.practices.filter { !["closed", "rejected"].contains($0.status) }.map(\.id))
        return workspace.tasks.filter { task in
            guard visible.contains(task.practice), task.done == 0, task.cancelled == 0 else { return false }
            switch self {
            case .blocked: return task.state == "blocked" || !task.blocked_reason.isEmpty
            case .decisions: return task.assignee == person.rawValue && ["quote_prepare", "owner_approval"].contains(task.workflow_key ?? "")
            case .quotes: return task.assignee == person.rawValue && task.workflow_key == "quote_send"
            case .followups: return task.assignee == person.rawValue && task.workflow_key == "followup"
            case .checks: return task.assignee == person.rawValue && ["feasibility", "trade_idraulico", "trade_muratura", "trade_altro", "equipment", "conformity"].contains(task.workflow_key ?? "")
            case .materials: return task.assignee == person.rawValue && ["material_list", "supplier_request", "supplier_quote", "material_order", "material_ready"].contains(task.workflow_key ?? "")
            }
        }.sorted { a, b in
            if a.overdue != b.overdue { return a.overdue }
            return (a.due ?? "9999", a.id) < (b.due ?? "9999", b.id)
        }
    }
    public func extras(in workspace: Workspace, as person: Person) -> [Extra] {
        guard self == .decisions, person == .mattia else { return [] }
        let ids = Set(workspace.practices.filter { !["closed", "rejected"].contains($0.status) }.map(\.id))
        return workspace.extras.filter { $0.status == "pending" && ids.contains($0.practice) }
    }
    public func count(in workspace: Workspace, as person: Person) -> Int {
        let tasks = tasks(in: workspace, as: person)
        return self == .blocked ? Set(tasks.map(\.practice)).count : tasks.count + extras(in: workspace, as: person).count
    }
}

public enum PracticeAction: Equatable, Sendable {
    case field, survey, workflow(String), response, task(String), tasks, documents, signature(String), activity, equipment, workLog
}

public struct PracticeStep: Equatable, Sendable {
    public var title: String
    public var detail: String
    public var responsible: String
    public var action: PracticeAction?
    public init(_ title: String, _ detail: String, _ responsible: String, _ action: PracticeAction? = nil) {
        self.title = title; self.detail = detail; self.responsible = responsible; self.action = action
    }
}

public enum PracticeGuide {
    public static func needsSurvey(_ p: Practice) -> Bool { p.intake_type != "confirmed" && p.survey_completed_at == nil && p.status == "quote" }
    public static func canVisit(_ p: Practice, as person: Person) -> Bool {
        guard !["closed", "rejected"].contains(p.status) else { return false }
        return person == .mattia || (person == .ale && (needsSurvey(p) ? p.surveyor == "Ale" : p.assigned_to == "Ale"))
    }
    public static func next(_ p: Practice, in w: Workspace, as person: Person) -> PracticeStep {
        let tasks = ChecklistPlan.ordered(w.tasks.filter { $0.practice == p.id && $0.cancelled == 0 })
        let pending = tasks.filter { $0.done == 0 }
        let office = person != .ale
        let tech = person == .mattia || (person == .ale && p.assigned_to == "Ale")
        func taskStep(_ t: WorkTask) -> PracticeStep {

            return PracticeStep(t.state == "blocked" ? "Risolvi l’impedimento" : t.actionTitle,
                         t.blocked_reason.isEmpty ? t.title : t.blocked_reason, t.assignee, .task(t.id))
        }
        if ["closed", "rejected"].contains(p.status) {
            return PracticeStep(p.status == "closed" ? "Lavoro concluso" : "Preventivo non accettato", "Lo storico e gli allegati rimangono consultabili.", "")
        }
        if let blocked = pending.first(where: { !$0.blocked_reason.isEmpty && (person == .mattia || $0.assignee == person.rawValue) }) { return taskStep(blocked) }
        if needsSurvey(p) {
            guard canVisit(p, as: person) else { return PracticeStep("Sopralluogo da fare", "\(p.surveyor) aggiungerà rilievi, foto e verifiche da richiedere.", p.surveyor) }
            if !p.survey_notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !p.categories.isEmpty {
                return PracticeStep("Concludi il sopralluogo", "Rilievi salvati. Conferma per assegnare le verifiche ai colleghi.", p.surveyor, .workflow("complete_survey"))
            }
            return PracticeStep("Compila il sopralluogo", "Cliente già registrato: aggiungi solo ciò che trovi sul posto.", p.surveyor, .field)
        }
        if p.status == "waiting" {
            if office, let followup=pending.first(where:{$0.workflow_key == "followup" && $0.state == "ready"}) { return taskStep(followup) }
            return PracticeStep(office ? "Registra risposta cliente" : "In attesa del cliente", "Fabi segue la risposta e il sollecito al preventivo.", "Fabiana", office ? .response : nil)
        }
        if p.status == "quote", tasks.contains(where: { $0.workflow_key == "quote_send" && $0.state == "ready" }) {
            return PracticeStep(office ? "Registra preventivo inviato" : "Preventivo da inviare", "Il file resta in Foto e documenti. Dopo l’invio parte il promemoria interno a Fabi.", "Fabiana", office ? .workflow("quote_sent") : nil)
        }
        if ["organize", "scheduled"].contains(p.status), p.appointment != nil, p.readiness?.ready == true, tech {
            return PracticeStep("Registra il fine intervento", "Quando hai finito, indica lavoro concluso oppure cosa resta da fare.", p.assigned_to, .workflow("report"))
        }
        if p.status == "working", person == .fabiana, let own=pending.first(where:{$0.assignee==person.rawValue && $0.state=="ready"}) { return taskStep(own) }
        if p.status == "working" || (p.status == "documents" && p.existing_work_at != nil && !tasks.contains(where:{$0.workflow_key == "run_work" && $0.done == 1}) && tech) {
            if w.extras.contains(where: { $0.practice == p.id && ["pending", "approved"].contains($0.status) }) {
                return PracticeStep("Controlla i lavori aggiuntivi", "Prima di terminare, gli extra devono essere valutati e completati.", "Mattia e " + p.assigned_to, .activity)
            }
            return PracticeStep(tech ? "Compila il fine intervento" : "Intervento in corso", "\(p.assigned_to) registra il lavoro eseguito e le eventuali cose da proseguire.", p.assigned_to, tech ? .workflow("report") : nil)
        }
        // Only offer executable checks. Waiting/planned tasks stay visible without bypassing dependencies.
        let ready = pending.filter { $0.state == "ready" && $0.workflow_key != "close_review" }
        if let task = ready.first(where: { $0.assignee == person.rawValue }) ?? (person == .mattia ? ready.first : nil) {
            return taskStep(task)
        }
        if ["organize", "scheduled"].contains(p.status), p.appointment == nil, office {
            return PracticeStep("Fissa l’intervento", "Scegli giorno e ora nella stessa pratica. I controlli restano obbligatori prima di iniziare.", "Fabiana", .workflow("schedule_work"))
        }
        if p.status == "documents", office, pending.allSatisfy({ $0.workflow_key == "close_review" }) {
            if w.extras.contains(where: { $0.practice == p.id && ["pending", "approved"].contains($0.status) }) {
                return PracticeStep("Controlla i lavori aggiuntivi", "Ci sono extra ancora da valutare o completare.", "Mattia", .activity)
            }
            if w.reservations.contains(where: { $0.practice == p.id && ["reserved", "out"].contains($0.status) }) {
                return PracticeStep("Controlla le attrezzature", "Completa la restituzione delle attrezzature collegate.", p.assigned_to, .equipment)
            }
            return PracticeStep("Chiudi la pratica", "I controlli risultano completati. Il cloud ricontrolla tutto alla conferma.", "Fabiana", .workflow("close"))
        }
        if let waiting = pending.first {
            let prerequisite = waiting.waits.first
            return PracticeStep("In attesa di " + Person.label(prerequisite?.assignee ?? waiting.assignee), prerequisite?.title ?? (waiting.blocked_reason.isEmpty ? waiting.actionTitle : waiting.blocked_reason), prerequisite?.assignee ?? waiting.assignee, .tasks)
        }
        if person == .ale && p.status == "documents" {
            return PracticeStep("La tua parte è completata", "Fabi segue fattura di saldo e chiusura. Foto e documenti rimangono qui.", "Fabiana")
        }
        return PracticeStep("Tutto sotto controllo", "Consulta i dettagli e lo storico della pratica.", "")
    }
}

public enum ClientContact {
    public static func phoneURL(_ phone: String) -> URL? {
        let clean = phone.filter { $0.isASCII && ($0.isNumber || $0 == "+") }
        let digits = clean.filter(\.isNumber)
        guard (5...20).contains(digits.count), !clean.dropFirst().contains("+") else { return nil }
        return URL(string: "tel:" + clean)
    }
    public static func directionsURL(_ address: String) -> URL? {
        guard !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        var url = URLComponents(string: "https://maps.apple.com/")!
        url.queryItems = [URLQueryItem(name: "daddr", value: address), URLQueryItem(name: "dirflg", value: "d")]
        return url.url
    }
}

public extension WorkTask {
    /// Imperative copy for a task still to do; checklist labels describe the fact being confirmed.
    var actionTitle: String {
        let titles: [String: String] = ["survey": "Compila il sopralluogo", "feasibility": "Verifica la fattibilità tecnica",
         "material_list": "Definisci il materiale", "supplier_request": "Richiedi l’offerta al fornitore",
         "supplier_quote": "Verifica offerta e tempi", "quote_prepare": "Prepara il preventivo",
         "quote_send": "Registra l’invio del preventivo", "followup": "Sollecita la risposta",
         "deposit": "Registra la fattura di acconto", "material_order": "Registra l’ordine del materiale",
         "material_ready": "Controlla il materiale disponibile", "equipment": "Controlla attrezzatura e noleggi",
         "records": "Controlla ore e materiali", "balance_invoice": "Registra la fattura di saldo",
         "conformity": "Controlla la dichiarazione di conformità", "fiscal": "Completa i documenti fiscali"]
        return titles[workflow_key ?? ""] ?? shortTitle
    }
}
