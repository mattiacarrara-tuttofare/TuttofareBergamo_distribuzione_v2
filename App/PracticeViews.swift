import SwiftUI
import TuttofareCore

struct BookingView: View {
    @EnvironmentObject private var store: WorkspaceStore
    @Environment(\.dismiss) private var dismiss
    @State private var draft = BookingDraft()
    @State private var saving = false
    @State private var period = CalendarPeriod()
    let onCreated: (String) -> Void
    init(customer:Customer?=nil,confirmed:Bool=false,date:Date=Date(),onCreated:@escaping(String)->Void) {
        var value=BookingDraft();value.date=date;value.intakeType=confirmed ? "confirmed":"quote"
        if let customer {value.customerID=customer.id;value.firstName=customer.first_name;value.lastName=customer.last_name;value.phone=customer.phone;value.address=customer.address}
        _draft=State(initialValue:value);_period=State(initialValue:CalendarPeriod(start:date));self.onCreated=onCreated
    }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(store.isCloud ? "Cliente, appuntamento e indicazioni vengono salvati insieme. Potrai modificarli anche dopo." : "Demo: i dati restano solo in memoria.").font(BrandFont.footnote).foregroundStyle(.secondary)
                }
                Section("Chi è il cliente?") {
                    if store.isCloud {
                        Picker("Cliente",selection:Binding(get:{draft.customerID ?? ""},set:{id in draft.customerID=id.isEmpty ? nil:id;if let c=store.workspace.customers.first(where:{$0.id==id}){draft.firstName=c.first_name;draft.lastName=c.last_name;draft.phone=c.phone;draft.address=c.address}})) {Text("Nuovo cliente").tag("");ForEach(store.workspace.customers){Text($0.name+" · "+$0.address).tag($0.id)}}
                    }
                    TextField("Nome *", text: $draft.firstName)
                        .disabled(draft.customerID != nil)
                    TextField("Cognome *", text: $draft.lastName)
                        .disabled(draft.customerID != nil)
                    TextField("Indirizzo completo *", text: $draft.address)
                    TextField("Telefono", text: $draft.phone)
                        #if os(iOS)
                        .keyboardType(.phonePad)
                        #endif
                }
                Section("Cosa chiede?") {
                    if store.isCloud {Picker("Come partiamo?",selection:$draft.intakeType){Text("Sopralluogo e preventivo").tag("quote");Text("Lavoro già confermato").tag("confirmed")}}
                    TextField("Lavoro richiesto *", text: $draft.request, axis: .vertical).lineLimit(2...5)
                    TextField("Note per chi va dal cliente · es. avvisare prima", text: $draft.notes, axis: .vertical).lineLimit(3...6)
                    if draft.intakeType=="confirmed" {TradeSelector(trades:$draft.trades);Text("Si passa direttamente alla preparazione: verifiche, materiali, acconto e intervento.").font(BrandFont.caption).foregroundStyle(.secondary)}
                }
                Section("Contatto sul posto · facoltativo") {
                    TextField("Nome della persona da chiamare",text:$draft.contactName)
                    TextField("Telefono del contatto",text:$draft.contactPhone)
                    Text("Può essere diverso dal cliente: inquilino, custode o referente.").font(BrandFont.caption).foregroundStyle(.secondary)
                }
                Section("Quando e con chi?") {
                    CalendarPeriodPicker(value:$period)
                    Picker("Chi va dal cliente", selection: $draft.surveyor) { Text("Mattia").tag(Person.mattia); Text("Ale").tag(Person.ale) }
                    TextField("Condizioni particolari", text: $draft.special, axis: .vertical)
                }
                Section {
                    Label(draft.intakeType=="confirmed" ? "La pratica, l’appuntamento e gli incarichi di preparazione vengono creati insieme.":"La pratica e il compito del sopralluogo vengono creati insieme.", systemImage: "link").font(BrandFont.footnote)
                }
            }.brandedForm().brandedNavigation().navigationTitle(draft.intakeType=="confirmed" ? "Nuovo lavoro":"Fissa sopralluogo")
                .toolbar {ToolbarItem(placement:.cancellationAction){Button("Annulla"){dismiss()}.disabled(saving)}}
                .safeAreaInset(edge:.bottom,spacing:0) {
                    ActionFooter(title:"Salva appuntamento",busy:saving,enabled:period.valid && !(draft.intakeType=="confirmed" && draft.trades.isEmpty),hint:"Nome, cognome, indirizzo e lavoro richiesto sono obbligatori.") {
                        Task{saving=true;defer{saving=false};draft.date=period.starts;draft.minutes=period.minutes;draft.allDay=period.allDay;if let id=await store.book(draft){dismiss();onCreated(id)}}
                    }
                }
                .disabled(saving).interactiveDismissDisabled(saving)
                .alert("Controlla i dati",isPresented:Binding(get:{store.error != nil},set:{if !$0 {store.error=nil}})) { Button("Ho capito") {store.error=nil} } message: { Text(store.error ?? "") }
        }
        #if os(macOS)
        .frame(minWidth: 540, minHeight: 640)
        #endif
    }
}

struct TradeSelector:View {
    @Binding var trades:[String]
    var body:some View {
        ForEach(ServiceCatalog.all) { service in
            Toggle(isOn:Binding(get:{trades.contains(service.id)},set:{value in
                if value {if !trades.contains(service.id){trades.append(service.id)}}else{trades.removeAll{$0==service.id}}
            })) {
                HStack(spacing:12) {
                    Image(systemName:service.symbol).foregroundStyle(Brand.accent).frame(width:23)
                    VStack(alignment:.leading,spacing:4) {
                        Text(service.label).font(BrandFont.subheadline.weight(.semibold))
                        Text(service.detail).font(BrandFont.caption).foregroundStyle(.secondary)
                    }
                }.padding(.vertical,6)
            }
        }
    }
}

struct PracticesView: View {
    @EnvironmentObject private var store:WorkspaceStore
    @State private var search=""
    @State private var stage:String
    @State private var period="Settimana"
    @State private var booking=false
    @State private var created:String?
    init(initialStage:String="Preventivi"){_stage=State(initialValue:initialStage)}
    private var practices:[Practice] {ClientAgenda.find(in:store.workspace,query:search,period:period,stage:stage)}
    private var groups:[String] {stage=="Preventivi" ? ClientAgenda.quoteGroups:ClientAgenda.groups}
    var body:some View {
        ScrollView {LazyVStack(alignment:.leading,spacing:16) {
            Picker("Tipo di cliente",selection:$stage){Text("Preventivi").tag("Preventivi");Text("Lavori").tag("Lavori");Text("Archivio").tag("Archivio")}.pickerStyle(.segmented)
            Text(stage=="Preventivi" ? "Dal sopralluogo alla risposta del cliente. Quando accetta, la stessa scheda passa in Lavori.":stage=="Lavori" ? "Solo lavori accettati: preparazione, intervento e chiusura.":"Lavori chiusi e preventivi non accettati.").font(BrandFont.caption).foregroundStyle(.secondary)
            AppSearchField(prompt:"Cerca in "+stage.lowercased(),text:$search)
            if stage=="Lavori" {Picker("Periodo",selection:$period){Text("Settimana").tag("Settimana");Text("Tutti i lavori").tag("Tutti aperti")}.pickerStyle(.segmented)}
            ForEach(groups,id:\.self){group in
                let rows=practices.filter{(stage=="Preventivi" ? ClientAgenda.quoteGroup($0):ClientAgenda.group($0,in:store.workspace))==group}
                if !rows.isEmpty {HStack{Text(group).font(BrandFont.headline);Spacer();Text("\(rows.count)").font(BrandFont.caption.bold()).foregroundStyle(.secondary)};WorkspaceCards{ForEach(rows){p in ClientDirectoryCard(practice:p)}}}
            }
            if practices.isEmpty {EmptyPanel(title:"Nessun cliente in questa vista",detail:stage=="Lavori" ? "Apri Tutti i lavori per vedere quelli più avanti o senza data.":"I nuovi sopralluoghi e i preventivi in attesa compariranno qui.",symbol:"person.text.rectangle")}
        }.padding(20).workspaceWidth(1000)}.frame(maxWidth:.infinity).background(Brand.background).brandedNavigation().navigationTitle("Clienti")
        .toolbar{if store.person.canBook{Button{booking=true}label:{Label("Fissa sopralluogo",systemImage:"plus")}}}
        .sheet(isPresented:$booking){BookingView{created=$0}}
        .navigationDestination(isPresented:Binding(get:{created != nil},set:{if !$0{created=nil}})){if let created{PracticeView(id:created)}}
    }
}

enum PracticeSection: String, CaseIterable, Identifiable {
    case summary = "Da fare", files = "Documenti", tasks = "Note"
    var id: String { rawValue }
    var symbol: String { switch self { case .summary: "rectangle.grid.1x2"; case .tasks: "checklist"; case .files: "photo.on.rectangle" } }
}

struct PracticeView: View {
    @EnvironmentObject private var store: WorkspaceStore
    let id: String
    @State private var journeyPhase:Int?=nil
    @State private var section: PracticeSection
    @State private var editingSurvey = false
    @State private var editingDetails = false
    @State private var existingWork = false
    @State private var visiting = false
    @State private var activity = false
    @State private var workLog = false
    @State private var response = false
    @State private var equipment = false
    @State private var taskID: String?
    @State private var signatureReport: Report?
    @State private var workflowAction: WorkflowIntent?
    init(id: String, section: PracticeSection = .summary) { self.id = id; _section = State(initialValue: section) }
    private var practice: Practice? { store.workspace.practices.first { $0.id == id } }
    var body: some View {
        Group {
            if let p = practice {
                VStack(spacing: 0) {
                    Text(p.stageLabel).font(BrandFont.caption.weight(.medium)).foregroundStyle(Brand.accent).frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,20).padding(.vertical,8).background(Brand.surface)
                    PracticePhasePicker(practice:p,selected:$journeyPhase)
                    PracticeSectionBar(selection: $section)
                    ScrollView {
                        VStack(alignment: .leading, spacing: 20) {
                            switch section {
                            case .summary: summary(p)
                            case .tasks:
                                NavigationLink {DailyReportView(practice:id)}label:{Label("Rapportini di fine giornata",systemImage:"checkmark.rectangle.stack")}.buttonStyle(SecondaryActionStyle())
                                PracticeContactCard(practice:p)
                                Text("Note e richieste aggiuntive").font(BrandFont.headline)
                                if store.isCloud {
                                    Button { activity = true } label: { Label("Appunti ed extra", systemImage: "wrench.and.screwdriver").frame(maxWidth: .infinity) }.buttonStyle(SecondaryActionStyle())
                                    PracticeReminders(practice: p)
                                }
                                conversation
                            case .files:
                                if store.isCloud { PracticeFiles(practice: p) }
                                else { Panel { EmptyPanel(title: "Foto e documenti", detail: "Nel cloud trovi gli allegati della pratica e degli incarichi.", symbol: "photo.on.rectangle") } }
                                reports(p)
                            }
                        }.padding(20).workspaceWidth(900).frame(maxWidth: .infinity)
                    }
                }.background(Brand.background).brandedNavigation().navigationTitle(p.surnameFirst)
                    .toolbar {
                        if store.isCloud && store.person.canBook && !["closed", "rejected"].contains(p.status) {
                            ToolbarItem(placement: .primaryAction) {
                                Menu {
                                    Button("Modifica dati cliente e richiesta", systemImage: "pencil") { editingDetails = true }
                                    if PracticeGuide.needsSurvey(p) { Button("Sposta sopralluogo", systemImage: "calendar.badge.clock") { workflowAction = .reschedule_survey } }
                                    if !["closed", "rejected"].contains(p.status) { Button("Documenti fiscali", systemImage: "doc.text") { workflowAction = .fiscal } }
                                    if p.appointment != nil && ["organize", "scheduled"].contains(p.status) { Button("Sposta intervento", systemImage: "calendar") { workflowAction = .schedule_work } }
                                } label: { Image(systemName: "ellipsis").frame(width: 36, height: 36) }.accessibilityLabel("Altre azioni della pratica")
                            }
                        }
                    }
                    .onChange(of:p.status){_,_ in journeyPhase=nil}
                    .onChange(of:journeyPhase){_,_ in section = .summary}
                    .sheet(isPresented: $equipment) { NavigationStack { InventoryView().toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { equipment = false } } } } }
                    .sheet(isPresented: $editingSurvey) { SurveyView(practice: p) }
                    .sheet(isPresented: $editingDetails) { PracticeDetailsEditor(practice: p) }
                    .sheet(isPresented:$existingWork){ExistingWorkView(practice:p)}
                    .sheet(item: $workflowAction) { WorkflowSheet(practice: p, intent: $0) }
                    .sheet(item: $signatureReport) { ReportSignatureView(practice: p, report: $0) }
                    .sheet(isPresented: $workLog) { WorkLogEditor(practice:p) }
                    .sheet(isPresented: $activity) { NavigationStack { ScrollView { FieldPanel(practice: p).padding(20) }.background(Brand.background).brandedNavigation().navigationTitle("Sul lavoro").toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { activity = false } } } } }
                    .visitPresentation(isPresented: $visiting) { ClientVisitView(id: id) }
                    .confirmationDialog("Qual è la risposta del cliente?", isPresented: $response, titleVisibility: .visible) {
                        Button("Preventivo accettato") { workflowAction = .accept }
                        Button("Preventivo non accettato") { workflowAction = .reject }
                    }
                    .navigationDestination(isPresented: Binding(get: { taskID != nil }, set: { if !$0 { taskID = nil } })) { if let taskID { TaskView(id: taskID) } }
            } else { ContentUnavailableView("Pratica non disponibile", systemImage: "folder.badge.questionmark", description: Text("Controlla l’accesso e aggiorna i dati.")) }
        }
    }
    @ViewBuilder private func summary(_ p: Practice) -> some View {
        let step = PracticeGuide.next(p, in: store.workspace, as: store.person)
        PracticeContactCard(practice:p)
        if p.status=="waiting" {QuoteFollowupCard(practice:p)}
        if p.status != "waiting" && (journeyPhase ?? ClientAgenda.phase(p)) == ClientAgenda.phase(p) {
            if case .task = step.action { EmptyView() }
            else {NextStepCard(step:step) {act(step.action,practice:p)}}
        }

        if (journeyPhase ?? ClientAgenda.phase(p)) != 0 || ClientAgenda.phase(p) != 0 {
            PracticeTasks(id:p.id,selectedPhase:journeyPhase)
        }
        DisclosureGroup("Dati cliente e altri strumenti") {
        if store.isCloud && store.person.canBook && ["organize","scheduled","working"].contains(p.status) {Button("Aggiorna stato del lavoro"){existingWork=true}.buttonStyle(SecondaryActionStyle())}
        if let who=p.existing_work_by {Text("Stato registrato dall’ufficio · registrato da " + Person.label(who)).font(BrandFont.caption).foregroundStyle(.secondary)}

        ClientContactButtons(practice:p)
        Text(p.title).font(BrandFont.headline)

        if store.person.canBook && p.directoryGroup != "Archivio" {Button(p.urgent==true ? "Urgente · togli priorità":"Segna come urgente"){Task{_ = await store.perform("tf_practice_priority",id:p.id,changeID:UUID().uuidString,version:p.workflow_version ?? 0,action:"save",data:["urgent":p.urgent==true ? "false":"true"])}}.disabled(!store.isCloud || store.isBusy)}
        MaterialChecksCard(practice:p)
        if PracticeGuide.canVisit(p, as: store.person) && step.action != .field {
            Button { visiting = true } label: { Label("Sono dal cliente", systemImage: "location.circle").frame(maxWidth: .infinity) }.buttonStyle(SecondaryActionStyle())
        }
        PracticePartiesCard(practice:p)

        if p.work_cancelled == true || (p.survey_cancelled == true && p.survey_completed_at == nil) {Label("Appuntamento cancellato · scegli una nuova data",systemImage:"calendar.badge.exclamationmark").foregroundStyle(Brand.accent)}
        if let date = RomeDate.parse(PracticeGuide.needsSurvey(p) ? p.survey_at : p.appointment) {
            Panel {
                HStack(alignment: .top, spacing: 14) {
                    SymbolTile(symbol: "calendar")
                    VStack(alignment: .leading, spacing: 6) {
                        Text(PracticeGuide.needsSurvey(p) ? "Sopralluogo · \(p.surveyor)" : "Intervento · \(p.assigned_to)").font(BrandFont.subheadline.weight(.semibold))
                        Text(date, format: .dateTime.weekday(.wide).day().month().hour().minute()).font(BrandFont.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
        }

        if !p.survey_notes.isEmpty {
            Panel { DisclosureGroup("Rilievi del sopralluogo") {
                VStack(alignment: .leading, spacing: 12) {
                    Text(p.categories.map(ServiceCatalog.label).joined(separator: " · ")).font(BrandFont.caption.weight(.semibold)).foregroundStyle(Brand.accent)
                    Text(p.survey_notes).font(BrandFont.subheadline)
                    if PracticeGuide.needsSurvey(p) && PracticeGuide.canVisit(p, as: store.person) { Button("Modifica rilievi") { editingSurvey = true }.buttonStyle(SecondaryActionStyle()) }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12)
            } }
        }
        }
    }
    private var conversation: some View {
        let messages = store.workspace.messages.filter { $0.practice == id }
        return Group {
            if !messages.isEmpty {
                DisclosureGroup("Domande e risposte · \(messages.count)") {
                    VStack(spacing: 12) { ForEach(messages) { message in
                        NavigationLink { TaskView(id: message.task) } label: {
                            Panel { VStack(alignment: .leading, spacing: 8) { Text(Person.label(message.author)).font(BrandFont.caption.weight(.bold)).foregroundStyle(Brand.accent); Text(message.text).font(BrandFont.subheadline); Label("Apri la conversazione", systemImage: "arrow.up.right").font(BrandFont.caption).foregroundStyle(.secondary) } }
                        }.buttonStyle(.plain)
                    } }.padding(.top, 12)
                }.font(BrandFont.subheadline.weight(.medium))
            }
        }
    }
    @ViewBuilder private func reports(_ p: Practice) -> some View {
        let items = store.workspace.reports.filter { $0.practice == id }
        if !items.isEmpty {
            SectionHeading(title: "Rapporti di intervento")
            ForEach(items) { report in
                Panel { VStack(alignment: .leading, spacing: 12) {
                    Text(report.outcome == "completed" ? "Intervento finito" : report.outcome == "return_required" ? "Occorre tornare" : "Da proseguire").font(BrandFont.headline)
                    Text(report.notes)
                    if !report.materials.isEmpty { Text("Materiali: " + report.materials).font(BrandFont.subheadline).foregroundStyle(.secondary) }
                    ReportActions(practice: p, report: report)
                    if let date = RomeDate.parse(report.created) { Text(date, format: .dateTime.day().month().year().hour().minute()).font(BrandFont.caption).foregroundStyle(.secondary) }
                } }
            }
        }
    }
    private func act(_ action: PracticeAction?, practice: Practice) {
        guard let action else { return }
        switch action {
        case .field: visiting = true
        case .survey: editingSurvey = true
        case .workflow(let raw):
            if store.isCloud { workflowAction = WorkflowIntent(rawValue: raw) }
            else { store.error = "Bozza salvata. Per concludere e assegnare le verifiche entra nel cloud di prova." }
        case .response: response = true
        case .task(let id): taskID = id
        case .tasks: section = .summary
        case .documents: section = .files
        case .signature(let id): signatureReport = store.workspace.reports.first { $0.id == id }
        case .activity: activity = true
        case .workLog: workLog = true
        case .equipment: equipment = true
        }
    }
}

struct SurveyView: View {
    @EnvironmentObject private var store: WorkspaceStore
    @Environment(\.dismiss) private var dismiss
    let practice: Practice
    @State private var notes: String
    @State private var trades: Set<String>
    @State private var changeID = UUID().uuidString
    @State private var finishID = UUID().uuidString
    @State private var saving = false
    private func save(finish: Bool) {
        Task { saving=true; defer { saving=false }
            if await store.saveSurvey(practice.id,changeID:finish ? finishID : changeID,version:practice.workflow_version ?? 0,notes:notes,trades:trades.sorted(),finish:finish) { dismiss() }
        }
    }
    init(practice: Practice) { self.practice = practice; _notes = State(initialValue: practice.survey_notes); _trades = State(initialValue: Set(practice.categories)) }
    var body: some View {
        NavigationStack {
            Form {
                Section("Cliente già registrato") { Text(practice.client).font(BrandFont.headline); Text(practice.address).foregroundStyle(.secondary) }
                Section("Quali lavori servono?") {
                    TradeSelector(trades: Binding(get: { Array(trades) }, set: { trades = Set($0) }))
                }
                Section("Cosa hai visto? Cosa va verificato?") { TextEditor(text: $notes).frame(minHeight: 160) }
                Section { Text(store.isCloud ? "Aggiungi le foto nella pratica. «Salva e concludi» conserva questi rilievi e assegna le verifiche ai colleghi in un solo passaggio. Se devi continuare più tardi, salva una bozza." : "Questa dimostrazione salva una bozza in memoria. Il flusso dei passaggi successivi si prova nel cloud.").font(BrandFont.footnote).foregroundStyle(.secondary) }
            }.brandedForm().brandedNavigation().navigationTitle("Sopralluogo")
                .toolbar {ToolbarItem(placement:.cancellationAction){Button("Annulla"){dismiss()}.disabled(saving)}}
                .safeAreaInset(edge:.bottom,spacing:0) {
                    VStack(spacing: 8) {
                        if store.isCloud {
                            Button { save(finish: true) } label: { Label(saving ? "Salvataggio…" : "Salva e concludi sopralluogo", systemImage:"checkmark.circle").frame(maxWidth:.infinity) }
                                .buttonStyle(PrimaryActionStyle()).disabled(saving || notes.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || trades.isEmpty)
                        }
                        Button("Salva bozza") { save(finish: false) }.buttonStyle(SecondaryActionStyle()).disabled(saving)
                    }.padding(16).background(Brand.surface)
                }
                .disabled(saving).interactiveDismissDisabled(saving)
                .alert("Controlla il salvataggio",isPresented:Binding(get:{store.error != nil},set:{if !$0 {store.error=nil}})) { Button("Ho capito") {store.error=nil} } message: { Text(store.error ?? "") }
        }
        #if os(macOS)
        .frame(minWidth: 540, minHeight: 590)
        #endif
    }
}

struct TasksView: View {
    @EnvironmentObject private var store:WorkspaceStore
    @State private var scope="Per me"
    @State private var initialized=false
    @State private var search=""
    @State private var showCompleted=false
    @State private var create=false
    @State private var reminder:Reminder?
    @State private var oldEvent:CalendarItem?
    private var tasks:[WorkTask] {ChecklistPlan.ordered(store.workspace.tasks.filter{t in t.cancelled==0 && t.workflow_key != "quote_prepare" && (showCompleted || t.done==0) && scope != "Affidati" && (scope=="Team" || t.assignee==store.person.rawValue) && matches(t.title+" "+Person.label(t.assignee)+" "+(store.workspace.practices.first{$0.id==t.practice}?.surnameFirst ?? ""))})}
    private var reminders:[Reminder] {store.workspace.reminders.filter{r in (showCompleted || r.status=="open") && (scope=="Team" || (scope=="Affidati" ? r.creator_name==store.person.rawValue && r.recipient != store.person.rawValue:r.recipient==store.person.rawValue)) && matches(r.title+" "+Person.label(r.recipient)+" "+Person.label(r.creator_name)+" "+(store.workspace.practices.first{$0.id==r.practice}?.surnameFirst ?? ""))}.sorted{$0.sortDate<$1.sortDate}}
    private func matches(_ value:String)->Bool {search.clean.isEmpty || search.split(whereSeparator:{$0.isWhitespace}).allSatisfy{value.localizedStandardContains(String($0))}}
    var body:some View {
        ScrollView{LazyVStack(alignment:.leading,spacing:16){
            Button{create=true}label:{Label("Nuovo incarico",systemImage:"plus").frame(maxWidth:.infinity)}.buttonStyle(PrimaryActionStyle()).desktopActionWidth().disabled(!store.isCloud)
            Picker("Di chi sono gli incarichi?",selection:$scope){Text("Per me").tag("Per me");Text("Affidati da me").tag("Affidati");Text(store.person == .mattia ? "Tutto il team":"Team visibile").tag("Team")}.pickerStyle(.segmented)
            Text(scope=="Per me" ? "Queste sono le cose che deve fare \(store.person.displayName).":scope=="Affidati" ? "Le richieste che hai assegnato ai colleghi e il loro stato.":store.person == .mattia ? "Vedi gli incarichi di tutti, divisi per persona.":"Solo gli incarichi del team a cui hai accesso.").font(BrandFont.subheadline).foregroundStyle(.secondary)
            AppSearchField(prompt:"Cerca incarico, cliente o persona",text:$search)
            ForEach([store.person] + Person.allCases.filter{$0 != store.person}){member in
                let work=tasks.filter{$0.assignee==member.rawValue},other=reminders.filter{$0.recipient==member.rawValue}
                if !work.isEmpty || !other.isEmpty {HStack{Avatar(name:member.displayName);VStack(alignment:.leading,spacing:3){Text(member == store.person ? "Da fare da te": "Deve farlo "+member.displayName).font(BrandFont.headline);Text("\(work.count+other.count) attività").font(BrandFont.caption).foregroundStyle(.secondary)};Spacer()}
                    if !other.isEmpty {WorkspaceCards{ForEach(other){r in Button{reminder=r}label:{ReminderCard(item:r)}.buttonStyle(.plain)}}}
                    if !work.isEmpty {PersonCardLinks(rows:work)}
                }
            }
            if tasks.isEmpty && reminders.isEmpty {EmptyPanel(title:"Nessun incarico qui",detail:scope=="Affidati" ? "Premi Nuovo incarico e scegli il collega: lo ritroverai qui.":"Prova un’altra vista o cancella la ricerca.",symbol:"checklist")}
            let previous=store.workspace.calendar.filter{$0.scope != "office" && (showCompleted || $0.done==0) && (scope=="Team" || $0.assignee==store.person.rawValue) && matches($0.title+" "+$0.notes)}
            if !previous.isEmpty {DisclosureGroup("Impegni precedenti (\(previous.count))"){ForEach(previous){c in Button{oldEvent=c}label:{VStack(alignment:.leading){Text(c.title).font(BrandFont.headline);Text(Person.label(c.assignee)+" · "+(RomeDate.parse(c.due)?.formatted(date:.abbreviated,time:.shortened) ?? "")).font(BrandFont.caption)}}.buttonStyle(.plain).padding(.vertical,8)}}}
            Toggle("Mostra anche completati",isOn:$showCompleted).font(BrandFont.subheadline)
            NavigationLink(value:Destination.todos){Label("Apri la mia lista personale",systemImage:"checkmark.circle")}.buttonStyle(SecondaryActionStyle())
        }.padding(20).workspaceWidth(1000)}.frame(maxWidth:.infinity).background(Brand.background).brandedNavigation().navigationTitle("Incarichi")
        .sheet(item:$oldEvent){CalendarEntryView(item:$0,date:RomeDate.parse($0.due) ?? Date(),scope:$0.scope)}
        .sheet(isPresented:$create){ReminderEditor(kind:"quick")}.sheet(item:$reminder){ReminderDetail(id:$0.id)}
        .onAppear {if !initialized {scope=store.person == .mattia ? "Team":"Per me";initialized=true}}
    }
}

struct TaskDetailView: View {
    @EnvironmentObject private var store: WorkspaceStore
    let id: String
    @State private var parties=false
    @State private var reply = ""
    @State private var messageID = UUID().uuidString
    @State private var saving = false
    @State private var action:WorkflowIntent?
    var body: some View {
        Group {
            if let task = store.workspace.tasks.first(where: { $0.id == id }) {
                let practice=store.workspace.practices.first{$0.id==task.practice}
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Panel { VStack(alignment: .leading, spacing: 14) {
                            if let practice {Eyebrow(title:practice.client)}
                            Text(task.title).font(BrandFont.title2.weight(.bold))
                            Label(Person.label(task.assignee), systemImage: "person.crop.circle")
                            TaskBadge(task:task)
                            if let due = RomeDate.parse(task.due) { Text(due, format: .dateTime.day().month().hour().minute()).font(BrandFont.subheadline) }
                            NavigationLink {PracticeView(id:task.practice)}label:{Label("Apri la pratica collegata",systemImage:"folder").frame(maxWidth:.infinity)}.buttonStyle(SecondaryActionStyle())
                        } }
                        if let practice, ["owner_check","conformity"].contains(task.workflow_key ?? "") {PracticePartiesCard(practice:practice)}
                        if !task.result.isEmpty {Panel {VStack(alignment:.leading,spacing:8){Text("Esito registrato").font(BrandFont.headline);Text(task.result)}}}
                        if !task.waits.isEmpty {
                            Panel {VStack(alignment:.leading,spacing:10){Text("Prima serve").font(BrandFont.headline);ForEach(Array(task.waits.enumerated()),id:\.offset){_,wait in Label("\(Person.label(wait.assignee)) · \(wait.title)",systemImage:"hourglass").font(BrandFont.subheadline).foregroundStyle(.secondary)}}}
                        }
                        if !task.blocked_reason.isEmpty {Panel {Label(task.blocked_reason,systemImage:"exclamationmark.circle").foregroundStyle(Brand.accent)}}
                        if store.isCloud && task.done==0 && task.cancelled==0 && (store.person == .mattia || task.assignee==store.person.rawValue) {
                            VStack(alignment:.leading,spacing:12) {
                                if task.state=="ready" {
                                    if task.workflow_key == "owner_check" {Button("Verifica intestatario e proprietario"){parties=true}.buttonStyle(PrimaryActionStyle())}
                                    else if let intent=taskIntent(task) {Button(intent.title){action=intent}.buttonStyle(PrimaryActionStyle())}
                                    else {NavigationLink("Apri il sopralluogo nella pratica"){PracticeView(id:task.practice)}.buttonStyle(PrimaryActionStyle())}
                                }
                                if !task.blocked_reason.isEmpty {Button("Il problema è risolto"){action = .unblock_task}.buttonStyle(SecondaryActionStyle())}
                                else {Button{action = .block_task}label:{Label("Segnala un impedimento",systemImage:"exclamationmark.circle").frame(maxWidth:.infinity)}.buttonStyle(SecondaryActionStyle())}
                            }
                        }
                        if store.isCloud,let practice {PracticeFiles(practice:practice,task:task)}
                        SectionHeading(title:"Domande e risposte",subtitle:"La conversazione rimane in questa pratica.")
                        ForEach(store.workspace.messages.filter { $0.task == id }) { message in
                            Panel { VStack(alignment: .leading, spacing: 8) { Text(Person.label(message.author)).font(BrandFont.caption.weight(.bold)).foregroundStyle(Brand.accent); Text(message.text);if store.isCloud,let practice {LinkedFiles(context:AttachmentContext(practice:practice.id,task:task.id,message:message.id),title:practice.client,editable:!["closed","rejected"].contains(practice.status) && (store.person != .ale || task.assignee=="Ale"))} } }
                        }
                        if store.person != .ale || task.assignee == "Ale" {
                            Panel { VStack(alignment: .leading, spacing: 14) {
                                TextField("Scrivi una domanda o una risposta", text: $reply, axis: .vertical).lineLimit(3...8)
                                Button(saving ? "Salvataggio…" : "Salva nella pratica") { Task { saving=true; defer {saving=false}; if await store.reply(id, messageID:messageID, text: reply) { reply = ""; messageID=UUID().uuidString } } }.buttonStyle(PrimaryActionStyle()).disabled(saving || reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                            } }
                        }
                    }.padding(20).workspaceWidth(1000)
                }.frame(maxWidth: .infinity).background(Brand.background).brandedNavigation().navigationTitle("Incarico")
                    .sheet(isPresented:$parties){if let practice {PracticePartiesEditor(practice:practice)}}
                    .sheet(item:$action) {intent in if let practice {WorkflowSheet(practice:practice,intent:intent,task:task)}}
            } else { ContentUnavailableView("Incarico non disponibile", systemImage: "checklist") }
        }
    }
    private func taskIntent(_ task:WorkTask)->WorkflowIntent? {
        switch task.workflow_key {
        case "survey":nil
        case "quote_send":.quote_sent
        case "schedule":.schedule_work
        case "run_work":store.workspace.practices.first{$0.id==task.practice}?.status=="working" ? .report : .start_work
        case "close_review":.close
        default:.complete_task
        }
    }
}
