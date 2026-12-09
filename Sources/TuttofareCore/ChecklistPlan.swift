import Foundation

/// Plans local checkmarks only. The existing server workflow still validates every save.
public enum ChecklistPlan {
    /// An immediate check can only confirm an already executable task.
    public static func canCompleteNow(_ task: WorkTask, as person: Person) -> Bool {
        canSelect(task, selected: [], tasks: [task], as: person) && task.state == "ready"
    }
    public static func missingRequirement(_ task: WorkTask, in workspace: Workspace) -> String? {
        if ["quote_file","signed_quote","conformity"].contains(task.workflow_key ?? ""), !workspace.documents.contains(where: { $0.practice == task.practice && $0.task == task.id && $0.mime == "application/pdf" && $0.category == (["quote_file","signed_quote"].contains(task.workflow_key ?? "") ? "quote" : "reference") }) {
            return task.workflow_key == "quote_file" ? "Allega il preventivo in PDF." : task.workflow_key == "signed_quote" ? "Allega il preventivo firmato in PDF." : "Allega la dichiarazione in PDF per confermare."
        }
        if task.workflow_key == "work_checklist" {
            let scope=workspace.practices.first(where:{$0.id == task.practice})?.work_scope
            if scope?.confirmed_at == nil || scope?.items.isEmpty != false || scope?.items.contains(where:{!$0.done}) == true { return "Spunta le lavorazioni eseguite nell’elenco del preventivo." }
        }
        if task.workflow_key == "conformity", workspace.practices.first(where: { $0.id == task.practice })?.owner_verified_at == nil {
            return "Fabi deve verificare i dati del proprietario. Se la dichiarazione non serve, apri il controllo e indica il motivo."
        }
        return nil
    }
    public static func ordered(_ tasks: [WorkTask]) -> [WorkTask] {
        let keys = ["survey","feasibility","trade_idraulico","trade_muratura","trade_tinteggiatura","trade_fotovoltaico","trade_coordinamento","trade_manutenzione","trade_altro","material_list","supplier_request","supplier_quote","quote_prepare","quote_file","quote_send","followup","owner_check","scope_confirm","signed_quote","deposit","deposit_paid","material_order","material_ready","equipment","schedule","run_work","records","work_checklist","conformity","fiscal","owner_approval","balance_invoice","balance_paid","close_review"]
        return tasks.sorted { a,b in
            let ranks = ["blocked":0,"ready":1,"waiting":2,"planned":3,"done":4]
            let ar = ranks[a.state] ?? 5, br = ranks[b.state] ?? 5
            if ar != br { return ar < br }
            let ak=keys.firstIndex(of:a.workflow_key ?? "") ?? 99, bk=keys.firstIndex(of:b.workflow_key ?? "") ?? 99
            return (ak,a.due ?? "9999",a.id) < (bk,b.due ?? "9999",b.id)
        }
    }
    public static let quickKeys: Set<String> = [
        "feasibility", "trade_idraulico", "trade_muratura", "trade_altro", "trade_tinteggiatura", "trade_fotovoltaico", "trade_coordinamento", "trade_manutenzione", "material_list",
        "supplier_request", "supplier_quote", "followup", "deposit",
        "material_order", "material_ready", "equipment", "balance_invoice", "balance_paid", "conformity", "fiscal", "quote_file", "signed_quote", "deposit_paid", "work_checklist"
    ]
    public static func canManage(_ task: WorkTask, as person: Person) -> Bool {
        person == .mattia || task.assignee == person.rawValue
    }
    public static func canSelect(_ task: WorkTask, selected: Set<String>, tasks: [WorkTask], as person: Person) -> Bool {
        guard quickKeys.contains(task.workflow_key ?? ""), canManage(task, as: person),
              task.done == 0, task.cancelled == 0, task.blocked_reason.isEmpty,
              ["ready", "waiting"].contains(task.state) else { return false }
        // A ready state comes from the server, which can see completed prerequisites hidden from this role.
        if task.state == "ready" { return true }
        guard !task.waits.isEmpty else { return false }
        return task.waits.allSatisfy { wait in
            guard let id=wait.id, let dependency = tasks.first(where: { $0.id == id && $0.practice == task.practice && $0.cancelled == 0 }),
                  task.dependencies.contains(dependency.workflow_key ?? "") else { return false }
            return selected.contains(dependency.id)
        }
    }
    public static func orderedSelection(_ selected: Set<String>, tasks: [WorkTask], as person: Person) -> [WorkTask] {
        var ordered: [WorkTask] = []
        var accepted: Set<String> = []
        var remaining = tasks.filter { selected.contains($0.id) }
        while let index = remaining.firstIndex(where: { canSelect($0, selected: accepted, tasks: tasks, as: person) }) {
            let task = remaining.remove(at: index)
            ordered.append(task)
            accepted.insert(task.id)
        }
        return ordered
    }
    /// Also drops dependent marks when a prerequisite is unticked or changed by a colleague.
    public static func validSelection(_ selected: Set<String>, tasks: [WorkTask], as person: Person) -> Set<String> {
        Set(orderedSelection(selected, tasks: tasks, as: person).map(\.id))
    }
}

public extension WorkTask {
    var shortTitle: String {
        let titles = [
            "feasibility": "Verifica tecnica", "material_list": "Materiale necessario definito",
            "supplier_request": "Richiesta al fornitore inviata", "supplier_quote": "Offerta e tempi ricevuti",
            "quote_file": "Allega il preventivo", "signed_quote": "Allega il preventivo firmato dal cliente", "deposit_paid": "Acconto del 50% ricevuto", "owner_approval": "Approva il lavoro prima del saldo", "work_checklist": "Tutte le voci verificate", "quote_prepare": "Preventivo preparato", "quote_send": "Invia il preventivo",
            "followup": "Sollecita la risposta", "deposit": "Fattura di acconto 50% inviata",
            "material_order": "Materiale ordinato", "material_ready": "Materiale disponibile",
            "equipment": "Attrezzatura verificata", "schedule": "Fissa l’intervento",
            "run_work": "Intervento e rapporto finale", "records": "Ore e materiali controllati",
            "balance_paid": "Saldo incassato", "balance_invoice": "Fattura di saldo inviata", "conformity": "Conformità consegnata, se dovuta",
            "fiscal": "Documenti fiscali pronti", "close_review": "Controlla e chiudi la pratica"
        ]
        return titles[workflow_key ?? ""] ?? title
    }
}
