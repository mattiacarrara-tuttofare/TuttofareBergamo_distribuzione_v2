import Foundation

/// A view of server-authorized work. Selecting a phase never changes the workflow.
public extension PracticeJourney {
    static let routeKeys = ["survey","feasibility","trade_idraulico","trade_muratura","trade_tinteggiatura","trade_fotovoltaico","trade_coordinamento","trade_manutenzione","trade_altro","material_list","supplier_request","supplier_quote","quote_file","scope_confirm","quote_send","followup","owner_check","signed_quote","deposit","deposit_paid","material_order","material_ready","equipment","schedule","run_work","records","work_checklist","conformity","fiscal","owner_approval","balance_invoice","balance_paid","close_review"]
    /// A completion changes its appearance, never its position in the shared route.
    static func route(_ tasks:[WorkTask])->[WorkTask] {
        tasks.filter{$0.cancelled==0 && $0.workflow_key != "quote_prepare"}.sorted { a,b in
            let ai=routeKeys.firstIndex(of:a.workflow_key ?? "") ?? 999,bi=routeKeys.firstIndex(of:b.workflow_key ?? "") ?? 999
            return (ai,a.id)<(bi,b.id)
        }
    }
    static func routeTitle(_ task:WorkTask)->String {
        ["signed_quote":"Preventivo firmato","quote_file":"Preventivo in PDF","deposit":"Fattura acconto 50%","deposit_paid":"Acconto ricevuto","material_ready":"Materiale pronto","equipment":"Attrezzatura e noleggi","scope_confirm":"Elenco dei lavori","work_checklist":"Verifica lavori eseguiti","run_work":"Intervento e rapporto","owner_approval":"Approva il lavoro","conformity":"Dichiarazione di conformità","balance_invoice":"Fattura di saldo","close_review":"Chiudi la pratica"][task.workflow_key ?? ""] ?? task.shortTitle
    }
    static func confirmation(_ task:WorkTask)->String {
        guard task.done==1 else { return "" }
        let prefix=task.result.hasPrefix("Non necessario:") ? "Non necessario" : "Completato"
        guard let actor=task.confirmed_by,!actor.isEmpty else {return prefix}
        return prefix + " da " + Person.label(actor)
    }
    static func technical(_ t:WorkTask)->Bool {
        let key=t.workflow_key ?? ""
        return ["feasibility","material_list","supplier_request","supplier_quote"].contains(key) || key.hasPrefix("trade_")
    }
    static func phase(_ t:WorkTask)->Int {
        switch t.workflow_key ?? "" {
        case "survey": return 0
        case "signed_quote","deposit","deposit_paid","material_order","material_ready","equipment","schedule","run_work": return 2
        case "owner_approval","balance_invoice","balance_paid","conformity","fiscal","work_checklist","close_review","records": return 3
        default: return 1
        }
    }
    static func visible(_ tasks:[WorkTask])->[WorkTask] {ChecklistPlan.ordered(tasks.filter{$0.cancelled==0 && $0.workflow_key != "quote_prepare"})}
    static func remaining(_ rows:[WorkTask])->Int {
        route(rows).filter{$0.done==0}.count
    }
    static func summary(_ rows:[WorkTask])->String {
        if rows.isEmpty { return "Nessun controllo in questa fase" }
        if rows.allSatisfy({$0.done==1}) { return "Completato" }
        if rows.contains(where:{$0.state=="blocked" && $0.done==0}) { return "Serve una verifica" }
        if rows.contains(where:{$0.state=="ready" && $0.done==0}) { return "Può procedere" }
        return "In attesa"
    }
}
