import SwiftUI
import TuttofareCore

struct RemindersView:View {
    @EnvironmentObject private var store:WorkspaceStore
    @State private var filter="Miei"
    @State private var search=""
    @State private var create=false
    @State private var kind="reminder"
    @State private var selected:Reminder?
    private var items:[Reminder]{store.workspace.reminders.filter {r in
        (search.isEmpty || (r.title+" "+r.notes).localizedCaseInsensitiveContains(search)) && (filter=="Miei" ? r.recipient==store.person.rawValue && r.status=="open":filter=="Affidati" ? r.creator_name==store.person.rawValue && r.recipient != store.person.rawValue:r.status != "open")
    }}
    var body:some View {
        ScrollView {VStack(spacing:16){
            Picker("Mostra",selection:$filter){Text("Miei").tag("Miei");Text("Affidati").tag("Affidati");Text("Archivio").tag("Archivio")}.pickerStyle(.segmented)
            if items.isEmpty {EmptyPanel(title:"Nessun promemoria qui",detail:"Aggiungi un promemoria per te o affidalo a un collega.",symbol:"bell")}
            ForEach(items){item in Button{selected=item}label:{ReminderCard(item:item)}.buttonStyle(.plain)}
        }.padding(20).workspaceWidth(1000)}.frame(maxWidth:.infinity).background(Brand.background).brandedNavigation().navigationTitle("Promemoria e incarichi")
            .searchable(text:$search,prompt:"Cerca un promemoria")
            .toolbar {Menu{Button("Nuovo promemoria"){kind="reminder";create=true};Button("Incarico rapido"){kind="quick";create=true}}label:{Label("Nuovo",systemImage:"plus")}.disabled(!store.isCloud)}
            .sheet(isPresented:$create){ReminderEditor(kind:kind)}.sheet(item:$selected){ReminderDetail(id:$0.id)}
    }
}
struct ReminderCard:View {
    @EnvironmentObject private var store:WorkspaceStore
    let item:Reminder
    var body:some View {Panel{VStack(alignment:.leading,spacing:10){
        HStack{Label(item.kind=="quick" ? "Incarico rapido":"Promemoria",systemImage:item.kind=="quick" ? "bolt":"bell").font(BrandFont.caption).foregroundStyle(.secondary);Spacer();if item.urgent==1{StatusPill(text:"Urgente")};if item.status != "open" {Text(item.status=="done" ? "Completato":"In pausa").font(BrandFont.caption)}}
        Text(item.title).font(BrandFont.headline);if let client=store.workspace.practices.first(where:{$0.id==item.practice}){Text(client.surnameFirst).font(BrandFont.caption).foregroundStyle(.secondary)};Text("Assegnato da "+Person.label(item.creator_name)).font(BrandFont.caption).foregroundStyle(.secondary);HStack{Text("Deve farlo "+Person.label(item.recipient)).font(BrandFont.caption.weight(.semibold));Spacer();Text(item.scheduleLabel).font(BrandFont.caption).foregroundStyle(.secondary)}
        if !item.blocked_reason.isEmpty{Label(item.blocked_reason,systemImage:"exclamationmark.circle").font(BrandFont.caption).foregroundStyle(Brand.accent)}
    }}}
}
struct ReminderEditor:View {
    @EnvironmentObject private var store:WorkspaceStore
    var item:Reminder?=nil
    var kind="reminder"
    var initialPractice:String=""
    var initialTiming:String="none"
    @State private var id=UUID().uuidString
    @State private var change=UUID().uuidString
    @State private var title=""
    @State private var notes=""
    @State private var recipient="Mattia"
    @State private var practice=""
    @State private var date=Date().addingTimeInterval(3600)
    @State private var rule="none"
    @State private var lead=15
    @State private var minutes=60
    @State private var urgent=false
    @State private var category="other"
    @State private var timing="none"
    var body:some View {
        OperationForm(title:kind=="quick" ? "Incarico rapido":"Promemoria",valid:!title.clean.isEmpty,save:{await store.perform("tf_reminder",id:item?.id ?? id,changeID:change,version:item?.version ?? 0,action:"save",data:["kind":item?.kind ?? kind,"title":title,"notes":notes,"recipient":recipient,"practice":practice,"timing":kind=="quick" ? timing:"time","due_on":kind=="quick" && timing=="day" ? PersonalAgenda.day(date):"","date":kind=="quick" && timing != "time" ? "":RomeDate.string(date),"repeat_rule":kind=="quick" && timing != "time" ? "none":rule,"lead_minutes":String(lead),"minutes":String(minutes),"urgent":urgent ? "true":"false","category":category])}) {
            Section("Cosa deve essere fatto?"){TextField("Es. Corso sicurezza, ritiro ricambi *",text:$title);TextField("Dettagli e indicazioni",text:$notes,axis:.vertical).lineLimit(3...7);Picker("Affida a",selection:$recipient){ForEach(Person.allCases){Text($0.displayName).tag($0.rawValue)}};PracticeSelector(selected:$practice);Text("Il cliente è facoltativo: lascia Nessun cliente per corsi, ritiri o attività interne.").font(BrandFont.caption).foregroundStyle(.secondary)}
            if kind=="quick" {Section("Tipo di incarico"){Picker("Situazione",selection:$category){Text("Ritorno dal cliente").tag("return");Text("Piccola riparazione").tag("repair");Text("Ritiro o consegna").tag("pickup");Text("Attività in ufficio").tag("office");Text("Corso o formazione").tag("course");Text("Altro").tag("other")};Toggle("Urgente",isOn:$urgent)}}
            if kind=="quick" {Section("Quando serve?") {
                Picker("Scadenza",selection:$timing){Text("Senza scadenza").tag("none");Text("Entro un giorno").tag("day");Text("Scadenza con ora").tag("time")}
                if timing=="day" {ConfirmedDatePicker("Da fare entro",selection:$date,dateOnly:true)}
                if timing != "time" {Text("Resta negli Incarichi. Non occupa il calendario: puoi affidare più cose per lo stesso giorno.").font(BrandFont.caption).foregroundStyle(.secondary)}
            }}
            if kind != "quick" || timing=="time" {Section("Quando ricordarlo?"){ConfirmedDatePicker("Data e ora",selection:$date);Picker("Ripeti",selection:$rule){Text("Una volta sola").tag("none");Text("Ogni giorno").tag("daily");Text("Da lunedì a venerdì").tag("weekdays");Text("Ogni settimana").tag("weekly");Text("Ogni mese").tag("monthly")};Picker("Avvisa prima",selection:$lead){Text("All’orario indicato").tag(0);Text("5 minuti").tag(5);Text("15 minuti").tag(15);Text("30 minuti").tag(30);Text("1 ora").tag(60);Text("1 giorno").tag(1440)}}}
            Section{Text("I promemoria personali sono visibili a te e a Mattia. Quelli affidati sono visibili anche a chi li ha creati. Gli incarichi restano nella lista di chi deve farli, anche con una scadenza. Tu e Fabi potete aggiungere separatamente un controllo nel calendario Ufficio. Mattia mantiene la vista completa.").font(BrandFont.caption).foregroundStyle(.secondary)}
        }.onAppear{if let item {title=item.title;notes=item.notes;recipient=item.recipient;practice=item.practice ?? "";date=RomeDate.parse(item.due_at) ?? RomeDate.parse((item.due_on ?? "")+"T12:00:00+01:00") ?? Date();timing=item.timing;rule=item.repeat_rule;lead=item.lead_minutes ?? 15;minutes=item.duration_minutes;urgent=item.urgent==1;category=item.category}else{recipient=store.person.rawValue;practice=initialPractice;timing=initialTiming}}
    }
}
private struct ReminderAction:Identifiable{let id:String;let item:Reminder}
struct ReminderDetail:View {
    @EnvironmentObject private var store:WorkspaceStore
    @Environment(\.dismiss) private var dismiss
    let id:String
    @State private var editing=false
    @State private var officeCheck=false
    @State private var deleteConfirmation=false
    @State private var deleting=false
    @State private var deleteChange=UUID().uuidString
    @State private var action:ReminderAction?
    private var item:Reminder?{store.workspace.reminders.first{$0.id==id}}
    var body:some View {
        NavigationStack {
            ScrollView {VStack(alignment:.leading,spacing:20){if let item {
                ReminderCard(item:item)
                if !item.notes.isEmpty{Panel{Text(item.notes)}}
                if let practice=item.practice,let p=store.workspace.practices.first(where:{$0.id==practice}) {NavigationLink{PracticeView(id:practice)}label:{Label("Apri la pratica di "+p.client,systemImage:"folder")}.buttonStyle(SecondaryActionStyle())}
                if item.can_complete && item.status=="open" {
                    Button("Segna completato"){action=ReminderAction(id:"complete",item:item)}.buttonStyle(PrimaryActionStyle()).disabled(!item.blocked_reason.isEmpty)
                    HStack{Button("Ricordamelo più tardi"){action=ReminderAction(id:"snooze",item:item)};if item.kind=="quick" {Button(item.blocked_reason.isEmpty ? "Segnala impedimento":"Risolvi impedimento"){action=ReminderAction(id:"block",item:item)}}}.buttonStyle(SecondaryActionStyle())
                }
                if item.can_manage && item.status != "done" {HStack{Button("Modifica"){editing=true};Button(item.status=="paused" ? "Riattiva":"Metti in pausa"){action=ReminderAction(id:item.status=="paused" ? "resume":"pause",item:item)}}.buttonStyle(SecondaryActionStyle())}
                if item.kind=="quick" && store.person != .ale {
                    OfficeCheckPanel(reminderID:item.id,create:{officeCheck=true})
                }
                if item.can_manage {Button(role:.destructive){deleteConfirmation=true}label:{Label("Elimina incarico",systemImage:"trash")}.buttonStyle(SecondaryActionStyle()).disabled(deleting)}
                ReminderFiles(reminder:item)
                DisclosureGroup("Cronologia") {ForEach((store.workspace.reminder_history ?? []).filter{$0.reminder==id}){h in VStack(alignment:.leading,spacing:5){Text(h.actor+" · "+actionLabel(h.action)).font(BrandFont.subheadline);if !h.note.isEmpty{Text(h.note).font(BrandFont.caption).foregroundStyle(.secondary)};if let date=RomeDate.parse(h.created){Text(date,format:.dateTime.day().month().hour().minute()).font(BrandFont.caption2).foregroundStyle(.secondary)}}.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,6)}}
            }else{EmptyPanel(title:"Incarico non disponibile",detail:"Aggiorna l’area di lavoro.")}}.padding(20).workspaceWidth(900)}.frame(maxWidth:.infinity).background(Brand.background).brandedNavigation().navigationTitle("Dettaglio incarico")
                .toolbar{ToolbarItem(placement:.cancellationAction){Button("Chiudi"){dismiss()}}}
                .confirmationDialog("Eliminare questo incarico?",isPresented:$deleteConfirmation,titleVisibility:.visible){
                    Button("Elimina incarico",role:.destructive){if let item {Task{deleting=true;defer{deleting=false};if await store.perform("tf_reminder",id:item.id,changeID:deleteChange,version:item.version,action:"delete",data:[:]){dismiss()}}}}
                    Button("Mantieni",role:.cancel){}
                }message:{Text("Scomparirà dalle liste di tutti e gli avvisi saranno fermati. Anche gli eventuali controlli Ufficio collegati saranno rimossi. La pratica cliente e i documenti restano conservati.")}
                .alert("Eliminazione non completata",isPresented:Binding(get:{store.error != nil},set:{if !$0 {store.error=nil}})){Button("Ho capito"){store.error=nil}}message:{Text(store.error ?? "")}
                .sheet(isPresented:$officeCheck){CalendarEntryView(date:Date().addingTimeInterval(86400),scope:"office",linkedReminder:id)}
                .sheet(isPresented:$editing){if let item{ReminderEditor(item:item,kind:item.kind)}}
                .sheet(item:$action){ReminderActionView(item:$0.item,action:$0.id)}
        }
        #if os(macOS)
        .frame(minWidth:600,minHeight:650)
        #endif
    }
    private func actionLabel(_ action:String)->String {["save":"Dati salvati","complete":"Completato","snooze":"Avviso rinviato","block":"Impedimento aggiornato","pause":"In pausa","resume":"Riattivato"][action] ?? action}
}
private struct ReminderActionView:View {
    @EnvironmentObject private var store:WorkspaceStore
    let item:Reminder
    let action:String
    @State private var change=UUID().uuidString
    @State private var note=""
    @State private var date=Date().addingTimeInterval(3600)
    var body:some View {
        OperationForm(title:action=="complete" ? "Completa incarico":action=="snooze" ? "Rinvia avviso":action=="block" ? "Impedimento":"Aggiorna promemoria",saveTitle:"Conferma",save:{await store.perform("tf_reminder",id:item.id,changeID:change,version:item.version,action:action,data:["note":note,"until":RomeDate.string(date)])}) {
            Section{Text(item.title).font(BrandFont.headline);Text(Person.label(item.recipient)).foregroundStyle(.secondary)}
            if action=="snooze" {Section{ConfirmedDatePicker("Nuovo avviso",selection:$date,in:Date()...Date().addingTimeInterval(31*86400))}}
            if action=="block" || action=="complete" {Section(action=="block" ? "Cosa manca?" : "Esito"){TextField(action=="block" ? "Lascia vuoto se il problema è risolto":"Note facoltative",text:$note,axis:.vertical).lineLimit(3...6)}}
            if action=="complete" && item.repeat_rule != "none" {Section{Text("Il prossimo promemoria verrà creato automaticamente mantenendo l’orario italiano.").font(BrandFont.subheadline)}}
            if action=="pause" {Section{Text("Gli avvisi vengono sospesi finché riattivi il promemoria.")}}
        }
    }
}
struct AlertsView:View {
    @EnvironmentObject private var store:WorkspaceStore
    @State private var reminder:Reminder?
    var body:some View {
        List {
            if !(store.workspace.stalled ?? []).isEmpty {StalledWorkPanel()}
            if store.workspace.alerts.isEmpty {EmptyPanel(title:"Nessun avviso",detail:"Qui trovi scadenze e aggiornamenti dei colleghi.",symbol:"bell")}
            ForEach(store.workspace.alerts) {alert in
                VStack(alignment:.leading,spacing:8) {
                    HStack {Text(alert.title).font(BrandFont.headline);Spacer();if alert.read_at==nil {Circle().fill(Brand.red).frame(width:8,height:8)}}
                    Text(alert.body).font(BrandFont.subheadline)
                    HStack {
                        if alert.link.hasPrefix("task:") {NavigationLink("Apri compito",value:Destination.task(String(alert.link.dropFirst(5))))}
                        else if alert.link.hasPrefix("practice:") {NavigationLink("Apri pratica",value:Destination.practice(String(alert.link.dropFirst(9))))}
                        else if alert.link.hasPrefix("calendar:"),let c=store.workspace.calendar.first(where:{$0.id==String(alert.link.dropFirst(9))}){NavigationLink("Apri promemoria Ufficio"){CalendarEntryView(item:c,date:RomeDate.parse(c.due) ?? Date(),scope:c.scope)}}
                        else if alert.link.hasPrefix("reminder:") {Button("Apri incarico"){reminder=store.workspace.reminders.first{$0.id==String(alert.link.dropFirst(9))}}}
                        Spacer()
                        if alert.read_at==nil {Button("Letto"){Task{await store.readAlert(alert.id)}}}
                    }
                }.padding(.vertical,8)
            }
        }.brandedList().brandedNavigation().navigationTitle("Avvisi").sheet(item:$reminder){ReminderDetail(id:$0.id)}
    }
}

struct StalledWorkPanel:View {
    @EnvironmentObject private var store:WorkspaceStore
    var body:some View {
        Panel {VStack(alignment:.leading,spacing:16){
            SectionHeading(title:"Lavori da riprendere",subtitle:"Nessun aggiornamento da almeno 3 giorni dopo la scadenza.")
            ForEach(store.workspace.stalled ?? []){item in
                NavigationLink {TaskView(id:item.id)}label:{HStack(alignment:.top,spacing:12){SymbolTile(symbol:"pause.circle",prominent:true);VStack(alignment:.leading,spacing:5){Text(store.workspace.practices.first{$0.id==item.practice}?.client ?? "Pratica").font(BrandFont.headline);Text(item.title).font(BrandFont.subheadline);Text(Person.label(item.assignee)).font(BrandFont.caption.weight(.medium)).foregroundStyle(Brand.accent)};Spacer(minLength:0);Image(systemName:"chevron.right").font(BrandFont.caption)}}.buttonStyle(.plain)
            }
        }}
    }
}
