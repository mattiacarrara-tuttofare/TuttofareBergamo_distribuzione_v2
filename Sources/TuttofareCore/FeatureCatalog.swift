import Foundation

public struct Feature: Identifiable, Sendable {
    public let id: String
    public let title: String
    public let symbol: String
    public let acceptance: String
    public let endpoints: [String]
}

/// This inventory defines parity with the existing app, not a claim of native completion.
public enum FeatureCatalog {
    public static let all: [Feature] = [
        .init(id: "booking", title: "Appuntamenti e sopralluoghi", symbol: "calendar.badge.plus", acceptance: "Nome, cognome, indirizzo, richiesta e data obbligatori; un solo cliente e una sola pratica dal primo appuntamento.", endpoints: ["practices", "surveys/[id]"]),
        .init(id: "customers", title: "Clienti e storico lavori", symbol: "person.text.rectangle", acceptance: "Tutti i lavori dello stesso cliente; collegamento esplicito senza unire persone omonime.", endpoints: ["customers", "practices/[id]"]),
        .init(id: "survey", title: "Foto, rilievi e verifiche", symbol: "camera", acceptance: "Riaprire la pratica dall’agenda, aggiungere foto e informazioni, scegliere i settori e avviare le verifiche.", endpoints: ["surveys/[id]", "photos", "observations"]),
        .init(id: "tasks", title: "Compiti e risposte", symbol: "checklist", acceptance: "Responsabile, scadenza, dipendenze, blocchi, domande e risposte conservate nella pratica.", endpoints: ["tasks", "tasks/[id]", "messages"]),
        .init(id: "quotes", title: "Preventivi e solleciti", symbol: "doc.text", acceptance: "Preparazione, file allegato, invio registrato, sollecito interno dopo 48 ore, accettazione o rifiuto.", endpoints: ["workflow/[id]", "tasks/[id]", "documents"]),
        .init(id: "supplies", title: "Fornitori e materiali", symbol: "shippingbox", acceptance: "Fattibilità, lista materiali, offerta fornitore, ordine e materiale disponibile per il giorno previsto.", endpoints: ["tasks/[id]", "documents", "workflow/[id]"]),
        .init(id: "preparation", title: "Organizzazione del lavoro", symbol: "wrench.and.screwdriver", acceptance: "Acconto del 50%, materiali, noleggi e appuntamento: nessun avvio finché mancano i passaggi necessari.", endpoints: ["workflow/[id]", "tasks/[id]", "practices/[id]"]),
        .init(id: "calendar", title: "Agenda e calendari riservati", symbol: "calendar", acceptance: "Giorno, settimana, mese e lista; Mattia rosso, Ale giallo, particolarità grigio; Ufficio e Tecnici separati dal server.", endpoints: ["calendar", "calendar/[id]", "calendar/preferences"]),
        .init(id: "reminders", title: "Promemoria e avvisi", symbol: "bell.badge", acceptance: "Personali o assegnabili, ripetizioni, rinvio e completamento; verificare avvisi reali con app chiusa e dispositivo offline.", endpoints: ["reminders", "reminders/[id]", "notifications"]),
        .init(id: "quick", title: "Incarichi rapidi e urgenze", symbol: "bolt", acceptance: "Ritorno dal cliente, piccola riparazione, ritiro o ufficio, con assegnatario, data, allegati e pratica facoltativa.", endpoints: ["reminders", "reminders/[id]", "documents"]),
        .init(id: "documents", title: "File e offerte PDF", symbol: "paperclip", acceptance: "File collegati alla pratica, alla risposta o all’incarico corretto; download e anteprima rispettano gli accessi.", endpoints: ["documents", "documents/[id]", "photos/[id]"]),
        .init(id: "report", title: "Fine intervento", symbol: "checkmark.seal", acceptance: "Esito, note, materiali, foto, ritorno se necessario, blocchi per extra non risolti.", endpoints: ["reports", "photos", "workflow/[id]"]),
        .init(id: "signature", title: "Firma e rapporto PDF", symbol: "signature", acceptance: "Firma riferita a uno specifico rapporto immutabile; nome, conferma di lettura, data e PDF scaricabile.", endpoints: ["signatures", "signatures/[id]"]),
        .init(id: "logs", title: "Ore e materiali utilizzati", symbol: "clock", acceptance: "Registrazioni per persona e lavoro; costi nascosti al tecnico e rettifiche tracciate.", endpoints: ["logs", "logs/[id]"]),
        .init(id: "extras", title: "Extra da approvare", symbol: "plus.rectangle.on.rectangle", acceptance: "Proposta con foto, approvazione o rifiuto di Mattia, completamento successivo; niente chiusura con extra sospesi.", endpoints: ["extras", "extras/[id]", "photos"]),
        .init(id: "equipment", title: "Attrezzature e mezzi", symbol: "truck.box", acceptance: "Inventario, prenotazioni senza sovrapposizioni, ritiro, restituzione e manutenzione.", endpoints: ["equipment", "reservations", "reservations/[id]"]),
        .init(id: "offline", title: "Note e foto senza rete", symbol: "wifi.slash", acceptance: "Attivazione esplicita, dati sul dispositivo protetti, coda visibile, stesso account e pratica ricontrollati prima della sincronizzazione, nessun duplicato.", endpoints: ["observations", "photos", "workspace"]),
        .init(id: "closure", title: "Saldo e documenti finali", symbol: "folder.badge.checkmark", acceptance: "Saldo, conformità se dovuta, documenti fiscali se richiesti e controllo finale prima di chiudere.", endpoints: ["tasks/[id]", "workflow/[id]", "documents"]),
        .init(id: "access", title: "Accessi personali", symbol: "lock.shield", acceptance: "Mattia tutto; Fabi pratiche e Ufficio; Ale lavori assegnati e Tecnici. Verifica del server anche sui file e dopo la revoca.", endpoints: ["workspace", "team"])
    ]
}
