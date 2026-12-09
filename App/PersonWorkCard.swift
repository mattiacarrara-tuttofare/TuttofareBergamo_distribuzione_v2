import SwiftUI
import TuttofareCore
import PDFKit

struct TaskView: View {
    @EnvironmentObject private var store: WorkspaceStore
    let id: String
    var body: some View {
        if let t=store.workspace.tasks.first(where:{$0.id==id}), let p=store.workspace.practices.first(where:{$0.id==t.practice}) {
            ScrollView {
                VStack(alignment:.leading,spacing:20) {
                    Text(p.surnameFirst).font(BrandFont.title2.bold())
                    ClientWorkStatus(practice:p)
                    PersonWorkCard(practice:p,person:t.assignee,group:PersonCardPlan.group(t,practice:p))
                    NavigationLink("Vedi tutto il cliente") { PracticeView(id:p.id) }.buttonStyle(SecondaryActionStyle())
                }.padding(20).workspaceWidth(1000)
            }.background(Brand.background).brandedNavigation().navigationTitle("Scheda di " + Person.label(t.assignee))
        } else { ContentUnavailableView("Incarico non disponibile",systemImage:"checklist") }
    }
}

struct PersonWorkCard: View {
    @EnvironmentObject private var store: WorkspaceStore
    let practice: Practice
    let person: String
    let group: String
    private var tasks: [WorkTask] { PracticeJourney.visible(store.workspace.tasks.filter{$0.practice==practice.id && $0.assignee==person && $0.cancelled==0 && PersonCardPlan.group($0,practice:practice)==group}) }
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            JourneyLegend()
            HStack { Text(Person.label(person)+" · "+group).font(BrandFont.headline);Spacer();Text("\(tasks.filter{$0.done==1}.count)/\(tasks.count)").font(BrandFont.caption).foregroundStyle(.secondary) }
            CompleteRouteList(practice:practice,tasks:tasks)
        }
    }
}

struct WorkScopeView: View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    @State private var editing=false
    @State private var saving=false
    private var current:Practice { store.workspace.practices.first{$0.id==practice.id} ?? practice }
    private var editable:Bool { store.isCloud && store.person != .ale && !["closed","rejected"].contains(current.status) }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            Text("Lavori del preventivo").font(BrandFont.headline)
            if let scope=current.work_scope,scope.confirmed_at != nil {
                Text("Elenco controllato da " + Person.label(scope.confirmed_by ?? "")).font(BrandFont.caption).foregroundStyle(.secondary)
                ForEach(scope.items) { item in
                    Button { Task { saving=true;defer{saving=false};_ = await store.perform("tf_scope",id:current.id,changeID:UUID().uuidString,version:current.workflow_version ?? 0,action:"check",data:["item":item.id,"done":item.done ? "false":"true"]) } } label: {
                        HStack(alignment:.top,spacing:12) {
                            Image(systemName:item.done ? "checkmark.circle.fill":"circle").font(.system(size:25)).foregroundStyle(item.done ? Brand.accent:Color.secondary)
                            VStack(alignment:.leading,spacing:4) {Text(item.title).font(BrandFont.subheadline).foregroundStyle(Brand.ink);if let who=item.by,item.done {Text("Verificato da " + Person.label(who)).font(BrandFont.caption).foregroundStyle(.secondary)}}
                            Spacer(minLength:0)
                        }.padding(.vertical,9).frame(minHeight:44)
                    }.buttonStyle(.plain).disabled(!editable || saving || current.decision != "accepted")
                }
                if current.decision != "accepted" && editable { Text("Le spunte saranno disponibili dopo l’accettazione del cliente.").font(BrandFont.caption).foregroundStyle(.secondary) }
                if let source=scope.source,let doc=store.workspace.documents.first(where:{$0.id==source}) {FileRow(id:source,name:doc.filename)}
            } else { Text("Allega il PDF, controlla le voci proposte e conferma l’elenco.").font(BrandFont.subheadline).foregroundStyle(.secondary) }
            if editable { Button(current.work_scope?.confirmed_at == nil ? "Prepara l’elenco dal PDF":"Correggi l’elenco") { editing=true }.buttonStyle(SecondaryActionStyle()) }
            if saving {ProgressView("Salvataggio…")}
        }.sheet(isPresented:$editing){QuoteScopeEditor(practice:current)}
    }
}

struct QuoteScopeEditor:View {
    @EnvironmentObject private var store:WorkspaceStore
    @Environment(\.dismiss) private var dismiss
    let practice:Practice
    var initialSource:String?=nil
    @State private var source=""
    @State private var lines=""
    @State private var busy=false
    @State private var problem=""
    @State private var reviewed=false
    @State private var uploading=false
    private var documents:[Document] { store.workspace.documents.filter{$0.practice==practice.id && $0.category=="quote" && $0.mime=="application/pdf"} }
    var body:some View {
        NavigationStack {
            Form {
                Section {Text(practice.surnameFirst).font(BrandFont.headline);Text("Le voci sono una proposta ricavata sul dispositivo. Confrontale con il PDF: puoi correggerle o aggiungerle. Una lavorazione per riga.").font(BrandFont.subheadline)}
                Section("Preventivo di riferimento") {
                    Picker("PDF",selection:$source) {Text(practice.intake_type=="confirmed" ? "Lavoro diretto, senza preventivo":"Scegli il preventivo").tag("");ForEach(documents){Text($0.filename).tag($0.id)}}
                    if let d=documents.first(where:{$0.id==source}) {FileRow(id:d.id,name:d.filename)}
                    Button("Allega preventivo") {uploading=true}
                    Button("Estrai le voci dal PDF") {Task{await extract()}}.disabled(source.isEmpty || busy)
                }
                Section("Controlla e correggi") {
                    TextEditor(text:$lines).frame(minHeight:200).onChange(of:lines){_,_ in reviewed=false}
                    Toggle("Ho confrontato tutte le voci con il preventivo",isOn:$reviewed)
                    if practice.work_scope?.confirmed_at != nil {Text("Confermando un nuovo elenco, le spunte finali e l’approvazione di Mattia saranno da rifare. Il vecchio elenco resta nel registro delle modifiche.").font(BrandFont.caption).foregroundStyle(.secondary)}
                }
                if !problem.isEmpty {Text(problem).foregroundStyle(Brand.accent)}
            }.brandedForm().brandedNavigation().navigationTitle("Elenco dei lavori")
                .toolbar{ToolbarItem(placement:.cancellationAction){Button("Chiudi"){dismiss()}.disabled(busy)}}
                .safeAreaInset(edge:.bottom){ActionFooter(title:"Conferma elenco",busy:busy,enabled:reviewed && (!source.isEmpty || practice.intake_type=="confirmed") && !lines.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty){Task{await save()}}}
                .interactiveDismissDisabled(busy).disabled(busy)
                .sheet(isPresented:$uploading){FileUploadView(context:AttachmentContext(practice:practice.id),title:practice.surnameFirst,initialCategory:"quote",offerExtraction:false)}
                .task {
                    if let initialSource {source=initialSource;await extract()}
                    else {source=practice.work_scope?.source ?? documents.last?.id ?? "";lines=practice.work_scope?.items.map(\.title).joined(separator:"\n") ?? "";if lines.isEmpty && !source.isEmpty {await extract()}}
                }
                .onChange(of:source){_,_ in reviewed=false}
        }
        #if os(macOS)
        .frame(minWidth:600,minHeight:650)
        #endif
    }
    private func extract() async {
        busy=true;problem="";reviewed=false;defer{busy=false}
        do {
            let(data,_,_)=try await store.downloadFile(source)
            guard let pdf=PDFDocument(data:data),!pdf.isLocked else {throw APIError.validation("Il PDF è protetto o non leggibile. Usa una copia leggibile.")}
            guard pdf.pageCount<=100 else {throw APIError.validation("Questo PDF supera 100 pagine. Inserisci le voci manualmente.")}
            let text=(0..<pdf.pageCount).compactMap{pdf.page(at:$0)?.string}.joined(separator:"\n")
            lines=QuoteItems.suggestions(text).joined(separator:"\n")
            problem=lines.isEmpty ? "Non ho trovato voci affidabili. Se il PDF è una scansione, scrivi qui le lavorazioni oppure usa un PDF con testo selezionabile.":"Controlla anche le righe lunghe e le voci su più righe: potrebbero richiedere una correzione."
        } catch {problem=error.localizedDescription}
    }
    private func save() async {
        busy=true;defer{busy=false}
        let items=lines.components(separatedBy:.newlines).map{$0.trimmingCharacters(in:.whitespacesAndNewlines)}.filter{!$0.isEmpty}
        guard (1...100).contains(items.count),items.allSatisfy({(2...500).contains($0.count)}),let data=try? JSONEncoder().encode(items),let value=String(data:data,encoding:.utf8) else {problem="Servono da 1 a 100 voci, ciascuna da 2 a 500 caratteri.";return}
        let p=practice
        if await store.perform("tf_scope",id:p.id,changeID:UUID().uuidString,version:p.workflow_version ?? 0,action:"confirm",data:["source":source,"items":value]) {dismiss()} else {problem=store.error ?? "Salvataggio non confermato.";store.error=nil}
    }
}

struct PersonCardLinks:View {
 @EnvironmentObject private var store:WorkspaceStore
 let rows:[WorkTask]
 private var practices:[Practice] {store.workspace.practices.filter{p in rows.contains{$0.practice==p.id}}}
 var body:some View {
  WorkspaceCards {ForEach(practices){p in
   let groups=rows.filter{$0.practice==p.id}.map{PersonCardPlan.group($0,practice:p)}.reduce(into:[String]()) {if !$0.contains($1){$0.append($1)}}
   ForEach(groups,id:\.self){group in link(practice:p,group:group)}
  }}
 }
 @ViewBuilder private func link(practice p:Practice,group:String)->some View {
  let groupRows=rows.filter{$0.practice==p.id && PersonCardPlan.group($0,practice:p)==group}
  if let anchor=groupRows.first {
   NavigationLink {TaskView(id:anchor.id)} label:{Panel{VStack(alignment:.leading,spacing:10){
    Text(p.surnameFirst).font(BrandFont.headline).foregroundStyle(Brand.ink)
    Text(group).font(BrandFont.subheadline).foregroundStyle(Brand.ink)
    HStack{Text(groupRows.allSatisfy{$0.done != 0} ? "Completato":groupRows.contains{$0.state=="blocked"} ? "Da sbloccare":groupRows.contains{$0.state=="ready"} ? "Puoi procedere":"In programma").fontWeight(.semibold);Spacer();Image(systemName:"chevron.right")}.font(BrandFont.caption).foregroundStyle(groupRows.contains{$0.state=="blocked"} ? Brand.accent:Color.secondary)
    if groupRows.contains(where:{$0.done==0}) {Text("Controlli da fare: \(groupRows.filter{$0.done==0}.count)").font(BrandFont.caption).foregroundStyle(.secondary)}
   }}}.buttonStyle(.plain)
  }
 }
}
