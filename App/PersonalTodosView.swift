import SwiftUI
import TuttofareCore

struct PersonalTodosView:View {
    @EnvironmentObject private var store:WorkspaceStore
    @State private var completed=false
    @State private var title=""
    @State private var search=""
    @State private var when="today"
    @State private var newID=UUID().uuidString
    @State private var newChange=UUID().uuidString
    @State private var saving=false
    @State private var editing:PersonalTodo?
    @State private var detailed=false
    @State private var lastCompleted:PersonalTodo?
    private var all:[PersonalTodo] {PersonalAgenda.ordered(store.workspace.todos ?? [])}
    private var rows:[PersonalTodo] {all.filter{(completed ? $0.done_at != nil:$0.done_at == nil) && (search.clean.isEmpty || ($0.title+" "+$0.notes).localizedCaseInsensitiveContains(search))}}
    private var quickDate:Date? {when=="none" ? nil:RomeDate.calendar.date(byAdding:.day,value:when=="tomorrow" ? 1:0,to:Date())}
    var body:some View {
        ScrollView {VStack(alignment:.leading,spacing:14){
            Text("Le tue cose da fare, separate dagli incarichi. Una spunta salva e toglie la voce dalla lista.").font(BrandFont.subheadline).foregroundStyle(.secondary)
            VStack(alignment:.leading,spacing:12){
                HStack(spacing:10){TextField("Cosa vuoi ricordarti?",text:$title).onSubmit{Task{await add()}};Button{Task{await add()}}label:{Image(systemName:"plus").font(BrandFont.headline).frame(width:46,height:46)}.buttonStyle(.borderedProminent).disabled(title.clean.isEmpty || saving || !store.isCloud).accessibilityLabel("Aggiungi alla tua agenda")}
                Picker("Quando",selection:$when){Text("Oggi").tag("today");Text("Domani").tag("tomorrow");Text("Senza data").tag("none")}.pickerStyle(.segmented)
                Button{detailed=true}label:{Label("Scegli data e promemoria",systemImage:"bell.badge")}.font(BrandFont.subheadline).disabled(!store.isCloud)
            }.padding(12).background(Brand.surface,in:RoundedRectangle(cornerRadius:BrandRadius.card))
            Picker("Mostra",selection:$completed){Text("Da fare").tag(false);Text("Completate").tag(true)}.pickerStyle(.segmented)
            if !all.isEmpty {HStack{Image(systemName:"magnifyingglass").foregroundStyle(.secondary);TextField("Cerca nella tua lista",text:$search)}.padding(14).background(Brand.surface,in:RoundedRectangle(cornerRadius:BrandRadius.card))}
            if let lastCompleted,!completed {HStack{Label("Completata",systemImage:"checkmark.circle.fill");Spacer();Button("Annulla"){Task{await undo(lastCompleted)}}}.font(BrandFont.subheadline).padding(14).background(Brand.tint,in:RoundedRectangle(cornerRadius:BrandRadius.card))}
            if rows.isEmpty{EmptyPanel(title:search.isEmpty ? (completed ? "Nessuna voce completata":"Fai spazio alle tue cose"):"Nessuna corrispondenza",detail:search.isEmpty ? "Aggiungi una voce in alto. La spunta salva subito; la scadenza non crea un appuntamento.":"Prova un’altra parola.",symbol:"checklist")}
            ForEach(completed ? [TodoSection.completed]:[.overdue,.today,.upcoming,.undated]){section in
                let items=rows.filter{PersonalAgenda.section($0)==section}
                if !items.isEmpty {VStack(alignment:.leading,spacing:10){
                    HStack{Label(section.title,systemImage:section.symbol).font(BrandFont.headline);Spacer();Text("\(items.count)").font(BrandFont.caption.bold())}.foregroundStyle(section == .overdue ? Brand.accent:Brand.ink)
                    ForEach(items){item in row(item)}
                }}
            }
            NavigationLink(value:Destination.reminders){Label("Promemoria con ripetizione",systemImage:"arrow.triangle.2.circlepath")}.buttonStyle(SecondaryActionStyle())
        }.padding(20).workspaceWidth(900)}.frame(maxWidth:.infinity).background(Brand.background).brandedNavigation().navigationTitle("Lista personale")
        .sheet(item:$editing){PersonalTodoEditor(item:$0)}
        .sheet(isPresented:$detailed){PersonalTodoEditor(initialTitle:title,initialDate:quickDate)}
    }
    private func row(_ item:PersonalTodo)->some View {
        HStack(alignment:.top,spacing:12){
            Button{Task{await toggle(item)}}label:{Image(systemName:item.done_at == nil ? "circle":"checkmark.circle.fill").font(.system(size:25)).frame(width:46,height:46)}.buttonStyle(.plain).foregroundStyle(Brand.accent).disabled(saving || !store.isCloud).accessibilityLabel(item.done_at == nil ? "Completa: "+item.title:"Riapri: "+item.title)
            Button{editing=item}label:{VStack(alignment:.leading,spacing:7){Text(item.title).font(BrandFont.headline).foregroundStyle(.primary).strikethrough(item.done_at != nil);if let day=item.due_on{Text("Entro "+todoDay(day)).font(BrandFont.caption).foregroundStyle(PersonalAgenda.section(item) == .overdue ? Brand.accent:Color.secondary)};if let date=RomeDate.parse(item.remind_at),item.done_at == nil{Label{Text(date,format:.dateTime.day().month(.abbreviated).hour().minute())}icon:{Image(systemName:"bell")}.font(BrandFont.caption).foregroundStyle(Brand.accent)};if !item.notes.isEmpty{Text(item.notes).font(BrandFont.subheadline).foregroundStyle(.secondary).lineLimit(2)}}.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,10)}.buttonStyle(.plain)
        }.padding(12).background(Brand.surface,in:RoundedRectangle(cornerRadius:BrandRadius.card)).overlay(RoundedRectangle(cornerRadius:BrandRadius.card).stroke(Brand.line))
    }
    private func add()async {guard !saving,!title.clean.isEmpty else{return};saving=true;defer{saving=false};if await store.perform("tf_todo",id:newID,changeID:newChange,action:"save",data:["title":title.clean,"due_on":quickDate.map{PersonalAgenda.day($0)} ?? ""]){title="";newID=UUID().uuidString;newChange=UUID().uuidString}}
    private func toggle(_ item:PersonalTodo)async {guard !saving else{return};saving=true;defer{saving=false};if await store.perform("tf_todo",id:item.id,changeID:UUID().uuidString,version:item.version,action:item.done_at == nil ? "complete":"reopen",data:[:]){lastCompleted=item.done_at == nil ? store.workspace.todos?.first{$0.id==item.id}:nil}}
    private func undo(_ item:PersonalTodo)async {await toggle(item);lastCompleted=nil}
}
struct PersonalTodoEditor:View {
    @EnvironmentObject private var store:WorkspaceStore
    var item:PersonalTodo?=nil
    var initialTitle=""
    var initialDate:Date?=nil
    @State private var title=""
    @State private var notes=""
    @State private var dated=false
    @State private var notified=false
    @State private var date=Date()
    @State private var alertDate=Date().addingTimeInterval(3600)
    @State private var change=UUID().uuidString
    @State private var id=UUID().uuidString
    var body:some View {
        OperationForm(title:item == nil ? "Nuova cosa da fare":"La tua cosa da fare",saveTitle:"Salva",valid:!title.clean.isEmpty,save:{await store.perform("tf_todo",id:item?.id ?? id,changeID:change,version:item?.version ?? 0,action:"save",data:["title":title,"notes":notes,"due_on":dated ? PersonalAgenda.day(date):"","remind_at":notified ? RomeDate.string(alertDate):""])}){
            Section("Solo per te"){TextField("Cosa devi fare?",text:$title);TextField("Note facoltative",text:$notes,axis:.vertical).lineLimit(3...6)}
            Section("Quando"){Toggle("Aggiungi una scadenza",isOn:$dated);if dated{ConfirmedDatePicker("Entro il",selection:$date,dateOnly:true)};Toggle("Ricordamelo",isOn:$notified);if notified{ConfirmedDatePicker("Data e ora dell’avviso",selection:$alertDate);Text("L’avviso compare nell’app. Le notifiche a telefono chiuso dipendono dall’attivazione del servizio e dai permessi del dispositivo.").font(BrandFont.caption).foregroundStyle(.secondary)}}
            Section{Text("Questa voce resta nella tua agenda personale, fuori dal calendario degli appuntamenti. Le copie di sicurezza aziendali includono anche queste voci.").font(BrandFont.caption).foregroundStyle(.secondary)}
        }.onAppear{title=item?.title ?? initialTitle;notes=item?.notes ?? "";dated=item == nil ? initialDate != nil:item?.due_on != nil;notified=item?.remind_at != nil;date=RomeDate.parse((item?.due_on ?? "")+"T12:00:00+01:00") ?? initialDate ?? Date();alertDate=RomeDate.parse(item?.remind_at) ?? Date().addingTimeInterval(3600)}
    }
}
private func todoDay(_ s:String)->String {guard let date=RomeDate.parse(s+"T12:00:00+01:00")else{return s};return date.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier:"it_IT")))}

struct PersonalTodoHomeCard:View {
    @EnvironmentObject private var store:WorkspaceStore
    @State private var saving=false
    private var items:[PersonalTodo]{PersonalAgenda.ordered((store.workspace.todos ?? []).filter{$0.done_at == nil})}
    var body:some View {
        Panel{VStack(alignment:.leading,spacing:12){
            NavigationLink(value:Destination.todos){HStack(spacing:12){SymbolTile(symbol:"checklist",prominent:true);VStack(alignment:.leading,spacing:4){Text("Lista personale").font(BrandFont.headline);Text("Lista personale · scadenze e promemoria").font(BrandFont.caption).foregroundStyle(.secondary)};Spacer();Text("\(items.count)").font(BrandFont.subheadline.bold()).padding(9).background(Brand.muted,in:Circle());Image(systemName:"arrow.up.right").font(BrandFont.caption)}}.buttonStyle(.plain)
            if items.isEmpty{Text("Annota al volo quello che non vuoi dimenticare.").font(BrandFont.subheadline).foregroundStyle(.secondary)}
            ForEach(items.prefix(2)){item in HStack(spacing:10){Button{Task{saving=true;defer{saving=false};_ = await store.perform("tf_todo",id:item.id,changeID:UUID().uuidString,version:item.version,action:"complete",data:[:])}}label:{Image(systemName:"circle").font(.system(size:23)).frame(width:42,height:44)}.buttonStyle(.plain).foregroundStyle(Brand.accent).disabled(saving || !store.isCloud).accessibilityLabel("Completa: "+item.title);NavigationLink(value:Destination.todos){Text(item.title).font(BrandFont.subheadline).frame(maxWidth:.infinity,alignment:.leading)}.buttonStyle(.plain)}}
        }}
    }
}
