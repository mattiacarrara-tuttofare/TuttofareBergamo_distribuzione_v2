import SwiftUI
import TuttofareCore

/// Retained by the signed-in workspace so a navigation change cannot discard a failed save.
@MainActor final class DailyReportDraft:ObservableObject {
    @Published var entry:DailyReportEntry
    @Published var outcome:String
    @Published var notes:String
    @Published var saving=false
    @Published var error:String?
    private weak var store:WorkspaceStore?
    private let user:String
    private var timer:Task<Void,Never>?
    private var pending:(id:String,change:String,version:Int,data:[String:String])?
    var dirty:Bool {outcome != (entry.outcome ?? "") || notes != entry.notes}
    init(entry:DailyReportEntry,store:WorkspaceStore,user:String) {
        self.entry=entry;self.outcome=entry.outcome ?? "";self.notes=entry.notes;self.store=store;self.user=user
    }
    func reconcile(_ fresh:DailyReportEntry) {
        if fresh != entry && fresh.version >= entry.version && !dirty && !saving && pending == nil {entry=fresh;outcome=fresh.outcome ?? "";notes=fresh.notes}
    }
    func changed(immediate:Bool=false) {
        timer?.cancel()
        timer=Task {if !immediate {do {try await Task.sleep(for:.milliseconds(700))}catch{return}};Task {await flush()}}
    }
    func flush() async {
        guard !saving,dirty || pending != nil,let store,store.workspace.actor.userId==user else{return}
        saving=true;error=nil
        defer {saving=false}
        do {
            repeat {
                if pending == nil {pending=(entry.report_id ?? UUID().uuidString,UUID().uuidString,entry.version,["day":entry.day,"person":entry.person,"event_key":entry.event_key,"outcome":outcome,"notes":notes])}
                guard let request=pending else{return}
                let updated=try await store.saveDaily(id:request.id,change:request.change,version:request.version,data:request.data)
                guard store.workspace.actor.userId==user else{return}
                entry=updated;pending=nil
            } while dirty
        } catch {self.error=error.localizedDescription}
    }
    func reload() async {
        guard let store, !saving else{return}
        do {
            let rows=try await store.dailyAgenda(day:entry.day,person:entry.person)
            guard let fresh=rows.first(where:{$0.id==entry.id}) else{error="Appuntamento non più disponibile.";return}
            pending=nil;entry=fresh;outcome=fresh.outcome ?? "";notes=fresh.notes;error=nil
        } catch {self.error=error.localizedDescription}
    }
}

struct DailyReportView:View {
    @EnvironmentObject private var store:WorkspaceStore
    @Environment(\.scenePhase) private var scenePhase
    var practice:String?=nil
    @State private var date=Date()
    @State private var person=""
    @State private var rows:[DailyReportEntry]=[]
    @State private var loading=true
    @State private var error:String?
    private var day:String {PersonalAgenda.day(date)}
    private var owner:Bool {store.workspace.actor.role == "owner"}
    private var query:String {(practice ?? "")+day+person+store.workspace.actor.userId}
    var body:some View {
        ScrollView {VStack(alignment:.leading,spacing:16) {
            Text(practice == nil ? "Un tocco per ogni appuntamento. La nota è facoltativa.":"Gli esiti registrati dal team per questo cliente.").font(BrandFont.subheadline).foregroundStyle(.secondary)
            if practice == nil {
                Panel {VStack(alignment:.leading,spacing:12){
                    HStack {
                        Button {move(-1)}label:{Image(systemName:"chevron.left").frame(width:44,height:44)}.accessibilityLabel("Giorno precedente")
                        ConfirmedDatePicker("Giornata",selection:$date,dateOnly:true,compact:true)
                        Button {move(1)}label:{Image(systemName:"chevron.right").frame(width:44,height:44)}.accessibilityLabel("Giorno successivo")
                        Spacer();Button("Oggi"){date=Date()}
                    }
                    if owner {Picker("Mostra",selection:$person){Text(store.person.displayName).tag("");Text("Tutti").tag("all");ForEach(Person.allCases.filter{$0 != store.person}){Text($0.displayName).tag($0.rawValue)}}.pickerStyle(.segmented)}
                    Text("\(rows.count) appuntamenti · scegli l’esito per ciascuno").font(BrandFont.subheadline.weight(.semibold))
                }}
            }
            if loading {ProgressView("Carico gli appuntamenti…").frame(maxWidth:.infinity)}
            if let error {Panel{VStack(alignment:.leading){Text(error).foregroundStyle(Brand.red);Button("Riprova"){Task{await load()}}}}}
            if !loading && error == nil && rows.isEmpty {EmptyPanel(title:practice == nil ? "Nessun appuntamento":"Nessun rapportino ancora",detail:practice == nil ? "Qui trovi gli appuntamenti assegnati nel calendario clienti e gli impegni del team. Le scadenze Ufficio restano separate.":"Le spunte di Fine giornata appariranno qui, collegate al cliente.",symbol:"checkmark.rectangle.stack")}
            ForEach(rows){entry in DailyReportCard(draft:store.dailyDraft(entry),history:practice != nil,showPerson:practice != nil || person == "all" || !person.isEmpty)}
            Text("Le spunte si salvano nel cloud quando c’è connessione. Registrano la giornata; la chiusura del lavoro resta nel percorso del cliente.").font(BrandFont.caption).foregroundStyle(.secondary)
        }.padding(20).workspaceWidth(800).frame(maxWidth:.infinity)}
        .background(Brand.background).brandedNavigation().navigationTitle(practice == nil ? "Fine giornata":"Rapportini")
        .task(id:query){await load()}.refreshable{await load()}
        .task {while !Task.isCancelled {do{try await Task.sleep(for:.seconds(60))}catch{return};if scenePhase == .active {await load()}}}
        .onChange(of:scenePhase){_,phase in if phase == .active {Task{await load()}}}
    }
    private func move(_ days:Int){if let value=RomeDate.calendar.date(byAdding:.day,value:days,to:date){date=value}}
    @MainActor private func load() async {
        let token=query;loading=true;error=nil
        do {let result:[DailyReportEntry];if let practice {result=try await store.dailyHistory(practice:practice)}else{result=try await store.dailyAgenda(day:day,person:person=="all" ? nil:person.isEmpty ? store.person.rawValue:person)}
            if token==query {for item in result {store.dailyDraft(item).reconcile(item)};rows=result;loading=false}
        }catch {if token==query {self.error=error.localizedDescription;loading=false}}
    }
}

private struct DailyReportCard:View {
    @ObservedObject var draft:DailyReportDraft
    let history:Bool
    let showPerson:Bool
    @State private var noteOpen=false
    @State private var confirmReload=false
    private var editable:Bool {draft.entry.editable && !history}
    var body:some View {
        Panel {VStack(alignment:.leading,spacing:12){
            HStack {
                Label(history ? draft.entry.day: draft.entry.timeLabel,systemImage:"clock").font(BrandFont.caption).foregroundStyle(.secondary)
                Spacer()
                if showPerson {Text(Person.label(draft.entry.person)).font(BrandFont.caption.bold()).foregroundStyle(personColor).padding(.horizontal,10).padding(.vertical,6).background(personColor.opacity(0.10),in:Capsule())}
            }
            Text(draft.entry.title).font(BrandFont.headline).fixedSize(horizontal:false,vertical:true)
            Text(draft.entry.kind+" · "+draft.entry.detail).font(BrandFont.caption).foregroundStyle(.secondary).lineLimit(3)
            if editable {
                HStack(alignment:.top,spacing:6){ForEach(DailyOutcome.allCases,id:\.rawValue){choice in
                    Button {draft.outcome=choice.rawValue;draft.changed(immediate:true)}label:{VStack(spacing:6){Image(systemName:choice.symbol).font(.system(size:20));Text(choice.label).font(BrandFont.caption.weight(.semibold)).multilineTextAlignment(.center)}.frame(maxWidth:.infinity,minHeight:64).padding(.vertical,4).foregroundStyle(draft.outcome==choice.rawValue ? Color.white:Brand.ink).background(draft.outcome==choice.rawValue ? Brand.ink:Brand.background,in:RoundedRectangle(cornerRadius:14))}
                        .buttonStyle(.plain).accessibilityAddTraits(draft.outcome==choice.rawValue ? .isSelected:[])
                }}
                if noteOpen || !draft.notes.isEmpty {
                    TextField("Cosa hai fatto o cosa manca? (facoltativo)",text:$draft.notes,axis:.vertical).lineLimit(2...6).textFieldStyle(.roundedBorder).onChange(of:draft.notes){_,_ in draft.changed()}
                } else {Button {noteOpen=true}label:{Label("Aggiungi una nota",systemImage:"text.bubble")}.font(BrandFont.caption).frame(minHeight:44)}
                if draft.saving {Label("Salvataggio…",systemImage:"arrow.triangle.2.circlepath").font(BrandFont.caption)}
                else if let error=draft.error {
                    Text(error).font(BrandFont.caption).foregroundStyle(Brand.red)
                    HStack{Button("Riprova salvataggio"){Task{await draft.flush()}};Button("Ricarica dal cloud"){confirmReload=true}}.font(BrandFont.caption).frame(minHeight:44)
                } else if draft.dirty {Text("Modifica da salvare…").font(BrandFont.caption)}
                else if draft.entry.report_id != nil {Label("Salvato",systemImage:"checkmark.icloud").font(BrandFont.caption).foregroundStyle(.secondary)}
            } else {
                Label(draft.entry.status?.label ?? "Da compilare",systemImage:draft.entry.status?.symbol ?? "circle.dashed").font(BrandFont.headline)
                if !draft.entry.notes.isEmpty {Text(draft.entry.notes).font(BrandFont.subheadline)}
            }
            if draft.entry.source_changed {Text("L’appuntamento è stato modificato. Questo esito conserva i dati della giornata registrata.").font(BrandFont.caption).foregroundStyle(.secondary)}
            if !history,let practice=draft.entry.practice {NavigationLink(value:Destination.practice(practice)){Label("Apri cliente",systemImage:"arrow.up.right")}.font(BrandFont.caption).frame(minHeight:36)}
        }}
        .onDisappear{if editable {Task{await draft.flush()}}}
        .alert("Ricaricare il rapportino?",isPresented:$confirmReload){Button("Annulla",role:.cancel){};Button("Ricarica",role:.destructive){Task{await draft.reload()}}}message:{Text("La nota non salvata su questo dispositivo verrà sostituita con quella nel cloud.")}
    }
    private var personColor:Color {draft.entry.person=="Ale" ? Color(hex:"896A00"):draft.entry.person=="Fabiana" ? Color(hex:"7951B0"):Brand.red}
}
