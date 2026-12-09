import SwiftUI
import TuttofareCore

struct SearchView: View {
    @EnvironmentObject private var store: WorkspaceStore
    @State private var query = ""
    @State private var reminder: Reminder?
    @State private var event: CalendarItem?
    private var results: [SearchHit] { WorkspaceSearch.find(query,in:store.workspace) }
    var body: some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:14) {
                AppSearchField(prompt:"Cliente, incarico, telefono o documento",text:$query)
                if query.trimmingCharacters(in:.whitespacesAndNewlines).count<2 {
                    Panel { EmptyPanel(title:"Da dove vuoi partire?",detail:"Scrivi almeno due caratteri: un cognome, una via o una parola del lavoro.",symbol:"text.magnifyingglass") }
                } else if results.isEmpty {
                    Panel { EmptyPanel(title:"Nessun risultato",detail:"Prova con una parola più breve o con il numero di telefono.",symbol:"magnifyingglass") }
                } else {
                    Eyebrow(title:"\(results.count) risultati"+(results.count==60 ? " · primi 60":""))
                    ForEach(results) { hit in result(hit) }
                }
            }.padding(20).workspaceWidth(900).frame(maxWidth:.infinity)
        }.background(Brand.background).navigationTitle("Cerca").brandedNavigation()

            .sheet(item:$reminder){ReminderDetail(id:$0.id)}
            .sheet(item:$event){CalendarEntryView(item:$0,date:RomeDate.parse($0.due) ?? Date(),scope:$0.scope)}
    }
    @ViewBuilder private func result(_ hit:SearchHit)->some View {
        switch hit.kind {
        case .practice: NavigationLink {PracticeView(id:hit.target)} label:{row(hit,symbol:"folder")}.buttonStyle(.plain)
        case .task: NavigationLink {TaskView(id:hit.target)} label:{row(hit,symbol:"checklist")}.buttonStyle(.plain)
        case .calendar: Button{event=store.workspace.calendar.first{$0.id==hit.target}}label:{row(hit,symbol:"calendar")}.buttonStyle(.plain)
        case .reminder: Button{reminder=store.workspace.reminders.first{$0.id==hit.target}}label:{row(hit,symbol:"bell")}.buttonStyle(.plain)
        case .file: Panel {VStack(alignment:.leading,spacing:10){FileRow(id:hit.target,name:hit.title);if let p=hit.practice{NavigationLink("Apri la pratica · "+hit.detail){PracticeView(id:p,section:.files)}.font(BrandFont.caption)}}}
        }
    }
    private func row(_ hit:SearchHit,symbol:String)->some View {
        Panel {HStack(spacing:14){SymbolTile(symbol:symbol,prominent:true);VStack(alignment:.leading,spacing:5){Text(hit.title).font(BrandFont.headline);Text(hit.detail).font(BrandFont.caption).foregroundStyle(.secondary).lineLimit(3)};Spacer(minLength:0);Image(systemName:"chevron.right").font(BrandFont.caption).foregroundStyle(.tertiary)}}
    }
}
