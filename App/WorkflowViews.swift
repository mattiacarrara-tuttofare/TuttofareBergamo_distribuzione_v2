import SwiftUI
import TuttofareCore

enum WorkflowIntent: String,Identifiable {
    case complete_survey, complete_task, block_task, unblock_task, quote_sent, accept, reject, schedule_work, reschedule_survey, start_work, report, close, fiscal
    var id:String {rawValue}
    var title:String {
        switch self {
        case .complete_survey:"Concludi il sopralluogo"
        case .complete_task:"Segna come completato"
        case .block_task:"Segnala un impedimento"
        case .unblock_task:"Risolvi l’impedimento"
        case .quote_sent:"Registra preventivo inviato"
        case .accept:"Il cliente ha accettato"
        case .reject:"Il cliente non ha accettato"
        case .schedule_work:"Fissa l’intervento"
        case .reschedule_survey:"Modifica appuntamento"
        case .start_work:"Inizia il lavoro"
        case .report:"Fine intervento"
        case .close:"Chiudi la pratica"
        case .fiscal:"Documenti fiscali"
        }
    }
    var explanation:String {
        switch self {
        case .complete_survey:"I rilievi resteranno nella pratica. Verranno creati gli incarichi tecnici e i passaggi per preparare il preventivo."
        case .complete_task:"Registra ciò che hai fatto. Il passaggio successivo si sblocca solo quando sono completate tutte le verifiche necessarie."
        case .block_task:"Scrivi cosa manca: sarà visibile insieme al tuo incarico."
        case .unblock_task:"Conferma che il problema è risolto. L’incarico torna disponibile quando anche i passaggi precedenti sono completi."
        case .quote_sent:"Conferma di avere già inviato il preventivo al cliente. Fabi troverà il sollecito interno tra 48 ore. Questo pulsante non invia messaggi al cliente."
        case .accept:"Verranno creati gli incarichi per acconto, materiale, attrezzatura e appuntamento."
        case .reject:"Gli incarichi ancora aperti verranno annullati. Note, risposte e storico resteranno nella pratica."
        case .schedule_work:"La data resterà collegata al cliente e comparirà nell’agenda del tecnico."
        case .reschedule_survey:"Sposti il sopralluogo nella stessa pratica. Cliente, foto, rilievi e domande restano collegati; il compito viene aggiornato con persona e orario."
        case .start_work:"Confermi che il lavoro può iniziare. Il sistema ricontrolla i passaggi di preparazione."
        case .report:"Indica se hai finito o devi tornare. Le note servono solo per ciò che rimane da fare."
        case .close:"Il sistema verifica che tutti gli incarichi siano conclusi. La pratica resterà consultabile nello storico."
        case .fiscal:"Indica se occorrono documenti per il recupero fiscale. Il controllo sarà assegnato a Fabi prima della chiusura."
        }
    }
}

struct WorkflowSheet: View {
    @EnvironmentObject private var store:WorkspaceStore
    @Environment(\.dismiss) private var dismiss
    let practice:Practice
    let intent:WorkflowIntent
    var task:WorkTask?=nil
    @State private var changeID=UUID().uuidString
    @State private var saving=false
    @State private var note=""
    @State private var notNeeded=false
    @State private var date=Date().addingTimeInterval(86400)
    @State private var minutes=120
    @State private var period=CalendarPeriod(start:Date().addingTimeInterval(86400),minutes:120)
    @State private var special=""
    @State private var outcome="completed"
    @State private var materials=""
    @State private var fiscal=false
    @State private var surveyor="Mattia"
    private var missing: String? {
        guard intent == .complete_task, !notNeeded, let task else { return nil }
        return ChecklistPlan.missingRequirement(task,in:store.workspace)
    }
    private var optional:Bool { ["supplier_request","supplier_quote","equipment","conformity","fiscal"].contains(task?.workflow_key ?? "") }
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    Text(practice.client).font(BrandFont.headline)
                    if let task {Text(task.title).font(BrandFont.subheadline)}
                    if let missing { Text(missing).foregroundStyle(Brand.accent) }
                    Text(task?.workflow_key == "followup" ? "Registra il contatto già fatto. Il prossimo promemoria sarà tra 2 giorni e resterà attivo fino alla risposta.":intent.explanation).font(BrandFont.subheadline).foregroundStyle(.secondary)
                }
                if [.complete_task,.block_task].contains(intent) {
                    Section(intent == .block_task ? "Cosa impedisce di proseguire?" : "Conferma il controllo") {
                        if optional && intent == .complete_task {
                            Toggle("Questo passaggio non serve",isOn:$notNeeded)
                            if notNeeded {
                                Label("Scrivi il motivo qui sotto per poter confermare.",systemImage:"info.circle").font(BrandFont.subheadline).foregroundStyle(Brand.accent)
                            }
                        }
                        if intent == .complete_task && !notNeeded {Text("Le note sono facoltative. Se hai già fatto il controllo, puoi confermare direttamente.").font(BrandFont.caption).foregroundStyle(.secondary)}
                        if notNeeded || !["conformity","owner_approval","signed_quote"].contains(task?.workflow_key ?? "") {TextField(notNeeded ? "Motivo obbligatorio" : "Nota facoltativa",text:$note,axis:.vertical).lineLimit(3...6)}
                    }
                }
                if intent == .schedule_work || intent == .reschedule_survey {
                    Section(intent == .reschedule_survey ? "Quando e con chi?" : "Appuntamento con \(practice.assigned_to)") {
                        if intent == .reschedule_survey {Picker("Chi va dal cliente",selection:$surveyor){Text("Mattia").tag("Mattia");Text("Ale").tag("Ale")}}
                        CalendarPeriodPicker(value:$period)
                        TextField("Condizioni particolari",text:$special,axis:.vertical).lineLimit(2...5)
                        if intent == .reschedule_survey {TextField("Note per il sopralluogo",text:$note,axis:.vertical).lineLimit(3...6)}
                    }
                }
                if intent == .report {
                    Section("Com’è andato il lavoro?") {
                        Picker("Esito",selection:$outcome) {Text("Finito").tag("completed");Text("Occorre tornare").tag("return_required");Text("Da proseguire").tag("paused")}
                        TextField(outcome == "completed" ? "Note facoltative" : "Cosa rimane da fare *",text:$note,axis:.vertical).lineLimit(4...8)
                        if outcome == "return_required" { ConfirmedDatePicker("Quando occorre tornare",selection:$date) }
                    }
                }
                if intent == .fiscal { Section { Toggle("Serve la pratica di recupero fiscale",isOn:$fiscal) } }
            }.brandedForm().brandedNavigation().navigationTitle(intent.title)
                .toolbar {ToolbarItem(placement:.cancellationAction) {Button("Annulla"){dismiss()}.disabled(saving)}}
                .safeAreaInset(edge:.bottom,spacing:0) {
                    ActionFooter(title:intent.title,busy:saving,enabled:valid,hint:valid ? "":missing ?? (notNeeded ? "Indica perché il passaggio non serve.":"Compila il campo richiesto per confermare.")){Task{await save()}}
                }
                .disabled(saving).interactiveDismissDisabled(saving)
                .onAppear {
                    fiscal=practice.fiscal_required==1
                    if intent == .reschedule_survey {
                        date=RomeDate.parse(practice.survey_at) ?? Date();minutes=practice.survey_minutes;surveyor=practice.surveyor;special=practice.survey_special;note=practice.booking_notes
                    } else if let existing=RomeDate.parse(practice.appointment) {date=existing;minutes=practice.work_minutes;special=practice.work_special}
                    period=CalendarPeriod(start:date,minutes:minutes,allDay:(intent == .reschedule_survey ? practice.survey_all_day:practice.work_all_day)==true)
                }
                .alert("Controlla il passaggio",isPresented:Binding(get:{store.error != nil},set:{if !$0 {store.error=nil}})) {Button("Ho capito"){store.error=nil}} message:{Text(store.error ?? "")}
        }
        #if os(macOS)
        .frame(minWidth:560,minHeight:530)
        #endif
    }
    private var valid:Bool {
        if missing != nil { return false }
        if [.schedule_work,.reschedule_survey].contains(intent) && !period.valid {return false}
        if intent == .block_task || (intent == .report && outcome != "completed") || notNeeded {return !note.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty}
        return true
    }
    private func save() async {
        saving=true;defer {saving=false}
        var data:[String:String]=[:]
        if let task {data["task"]=task.id}
        if [.complete_task,.block_task].contains(intent) {data["result"]=note;data["not_needed"]=notNeeded ? "true":"false"}
        if intent == .schedule_work {data.merge(period.data){_,new in new};data["special"]=special}
        if intent == .reschedule_survey {data.merge(period.data){_,new in new};data["special"]=special;data["notes"]=note;data["surveyor"]=surveyor}
        if intent == .report {data["outcome"]=outcome;data["notes"]=note;data["materials"]=materials;if outcome=="return_required" {data["return_date"]=RomeDate.string(date)}}
        if intent == .fiscal {data["required"]=fiscal ? "true":"false"}
        if await store.advance(practice:practice,changeID:changeID,action:intent.rawValue,data:data) {dismiss()}
    }
}

struct PracticeTasks: View {
    @EnvironmentObject private var store:WorkspaceStore
    let id:String
    var selectedPhase:Int?=nil
    var body:some View {
        if let p=store.workspace.practices.first(where:{$0.id==id}) {
            CompletePracticeRoute(practice:p,phase:selectedPhase ?? ClientAgenda.phase(p))
        }
    }
}
