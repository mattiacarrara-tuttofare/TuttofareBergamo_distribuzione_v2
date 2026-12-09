import Foundation

/// Local, conservative suggestions. The user always reviews the PDF before saving.
public enum QuoteItems {
    public static func suggestions(_ text: String) -> [String] {
        let verbs = #"(?i)\b(sostituzion\w*|sostituire|cambiare|riparazion\w*|riparare|installazion\w*|installare|fornitura|posa|montaggio|smontaggio|rimozion\w*|rimuovere|sistemazion\w*|sistemare|realizzazion\w*|realizzare|tinteggiatura|imbiancatura|verniciatura|manutenzion\w*|pulizia|collegamento|adeguamento|rifacimento|verifica|trasporto)\b"#
        let excluded = #"(?i)^(totale|subtotale|imponibile|iva\b|pagament\w*|acconto\b|saldo\b|condizion\w*|preventivo\b|cliente\b|intestatario\b|p\.\s*iva|codice fiscale|iban\b|scadenza\b|validit\w*|pagina\b|descrizione\b|quantit\w*|prezzo\b)"#
        var result: [String] = []
        for raw in text.prefix(250_000).components(separatedBy: .newlines) {
            var line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard line.range(of: excluded, options: .regularExpression) == nil else { continue }
            line = line.replacingOccurrences(of: #"^\s*(?:[•\-–]|\d+[.)])\s*"#, with: "", options: .regularExpression)
            line = line.replacingOccurrences(of: #"\s+(?:€\s*)?\d[\d.]*,\d{2}(?:\s*€)?(?:\s+.*)?$"#, with: "", options: .regularExpression)
            guard line.count >= 5, line.count <= 500, line.range(of: verbs, options: .regularExpression) != nil else { continue }
            if !result.contains(line) { result.append(line) }
            if result.count == 100 { break }
        }
        return result
    }
}

public enum PersonCardPlan {
    public static func group(_ task: WorkTask, practice: Practice) -> String {
        switch PracticeJourney.phase(task) {
        case 0: return "Sopralluogo"
        case 1: return task.assignee == "Fabiana" ? "Preventivo e dati cliente":"Sopralluogo e verifiche"
        case 2: return task.assignee == "Fabiana" ? "Prepara il lavoro":"Preparazione e intervento"
        default: return task.assignee == "Mattia" ? "La tua approvazione":task.assignee == "Fabiana" ? "Controllo finale e saldo":"Documenti del lavoro"
        }
    }
}
