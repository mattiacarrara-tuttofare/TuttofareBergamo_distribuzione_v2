import SwiftUI
import TuttofareCore

struct HomeView: View {
    let openSection:(Destination)->Void
    @EnvironmentObject private var store: WorkspaceStore
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var booking=false
    @State private var quickAssignment=false
    @State private var created:String?
    @State private var search=""
    @State private var appointment=false
    private var today:[AgendaEvent] {store.events.filter{Agenda.matches($0,scope:"Clienti") && RomeDate.calendar.isDateInToday($0.starts)}}
    private var openPractices:Int {store.workspace.practices.filter{$0.directoryGroup != "Archivio"}.count}
    private var personalCount:Int {(store.workspace.todos ?? []).filter{$0.done_at == nil}.count}
    private var workCount:Int {store.mine.count + store.workspace.reminders.filter{$0.status == "open" && $0.recipient == store.person.rawValue}.count}
    var body:some View {
        GeometryReader { geometry in
        ScrollView {VStack(spacing:0) {
            FirmaHomeHeader()
            VStack(alignment:.leading,spacing:20) {
                AppSearchField(prompt:"Cerca cliente, telefono o lavoro",text:$search)
                if !search.clean.isEmpty {
                    let found=ClientAgenda.find(in:store.workspace,query:search)
                    Text("\(found.count) risultati · anche nell’archivio").font(BrandFont.caption).foregroundStyle(.secondary)
                    ForEach(found){ClientDirectoryCard(practice:$0)}
                    if found.isEmpty {EmptyPanel(title:"Nessun cliente trovato",detail:"Prova con un cognome o una parola del lavoro.",symbol:"magnifyingglass")}
                } else {
                    LazyVGrid(columns:homeColumns(geometry.size.width),spacing:12) {
                        homeLink("Clienti",detail:"Settimana e urgenze",symbol:"person.text.rectangle",destination:.practices,prominent:true)
                        homeLink("Incarichi",detail:"Chi deve fare cosa",symbol:"checklist",destination:.tasks)
                        homeLink("Calendario",detail:"\(today.count) appuntamenti oggi",symbol:"calendar",destination:.agenda)
                        homeLink("Lista personale",detail:"\(personalCount) cose da ricordare",symbol:"checkmark.circle",destination:.todos)
                    }
                    homeLink("Fine giornata",detail:"I tuoi appuntamenti, tre spunte veloci",symbol:"checkmark.rectangle.stack",destination:.daily)
                    HStack(spacing:12){
                        NavigationLink {PracticesView(initialStage:"Preventivi")}label:{Panel{VStack(alignment:.leading,spacing:6){Label("Preventivi",systemImage:"doc.text").font(BrandFont.headline);Text("\(store.workspace.practices.filter{$0.directoryGroup=="Preventivi"}.count) aperti · \(store.workspace.practices.filter{ClientAgenda.followupDate($0).map{$0<=Date()}==true}.count) da sollecitare").font(BrandFont.caption)}}}.buttonStyle(.plain)
                        NavigationLink {PracticesView(initialStage:"Lavori")}label:{Panel{VStack(alignment:.leading,spacing:6){Label("Lavori",systemImage:"wrench.and.screwdriver").font(BrandFont.headline);Text("\(store.workspace.practices.filter{$0.directoryGroup=="Lavori"}.count) accettati").font(BrandFont.caption)}}}.buttonStyle(.plain)
                    }
                    ViewThatFits(in:.horizontal){HStack(spacing:10){quickActions};VStack(spacing:10){quickActions}}
                    if store.isOffline || !store.pending.isEmpty {NavigationLink(value:Destination.sync){Label("Controlla connessione e invii",systemImage:"arrow.up.circle")}}
                    let weekly=ClientAgenda.find(in:store.workspace,stage:"Lavori")
                    VStack(alignment:.leading,spacing:12) {
                        HStack{SectionHeading(title:"Lavori della settimana",subtitle:"Urgenze, appuntamenti e lavori da seguire.");Spacer();Button("Vedi tutti"){openSection(.practices)}.font(BrandFont.caption.bold()).frame(minHeight:44)}
                        ForEach(weekly.prefix(3)){ClientDirectoryCard(practice:$0)}
                        if weekly.isEmpty {Panel{EmptyPanel(title:"Settimana libera",detail:"Apri Clienti per i prossimi appuntamenti e i lavori da programmare.",symbol:"calendar")}}
                    }
                    VStack(alignment:.leading,spacing:12){
                        HStack{SectionHeading(title:"Oggi dai clienti");Spacer();Button("Apri"){openSection(.agenda)}.font(BrandFont.caption.bold()).frame(minHeight:44)}
                        ForEach(today.prefix(3)){EventCard(event:$0)}
                        if today.isEmpty {Text("Nessun appuntamento oggi.").font(BrandFont.subheadline).foregroundStyle(.secondary)}
                        ViewThatFits(in:.horizontal){HStack(spacing:10){privateCalendars};VStack(spacing:10){privateCalendars}}
                    }
                    if store.person != .fabiana {NavigationLink(value:Destination.presence){Label(store.person == .mattia ? "Dove si trova il team":"Il mio turno",systemImage:"location")}.buttonStyle(SecondaryActionStyle())}
                }
                NavigationLink(value:Destination.search){Label("Cerca anche incarichi e documenti",systemImage:"magnifyingglass")}.font(BrandFont.subheadline)
            }.padding(20)
        }.workspaceWidth(1000).frame(maxWidth:.infinity)}.background(Brand.background).navigationTitle("Home")
        #if os(iOS)
        .toolbar(.hidden,for:.navigationBar)
        #endif
        .sheet(isPresented:$booking){BookingView{created=$0}}
        .sheet(isPresented:$appointment){CalendarEntryView(date:Date().addingTimeInterval(3600),scope:"office")}
        .sheet(isPresented:$quickAssignment){ReminderEditor(kind:"quick")}
        .navigationDestination(isPresented:Binding(get:{created != nil},set:{if !$0{created=nil}})){if let created{PracticeView(id:created)}}
        }
    }
    @ViewBuilder private var quickActions:some View {
        Button{quickAssignment=true}label:{Label("Nuovo incarico",systemImage:"plus").frame(maxWidth:.infinity)}.buttonStyle(PrimaryActionStyle()).disabled(!store.isCloud)
        if store.person.canBook {Menu{Button("Sopralluogo da un cliente"){booking=true};Button("Scadenza o nota Ufficio"){appointment=true}}label:{Label("Fissa appuntamento",systemImage:"calendar.badge.plus").frame(maxWidth:.infinity)}.buttonStyle(SecondaryActionStyle())}
    }
    @ViewBuilder private var privateCalendars:some View {
        if store.person != .ale {Button{openSection(.officeCalendar)}label:{Label("Ufficio · riservato",systemImage:"lock").frame(maxWidth:.infinity)}.buttonStyle(SecondaryActionStyle())}
    }
    private func homeColumns(_ width:CGFloat)->[GridItem] {
        #if os(macOS)
        let count = width >= 940 ? 4 : width >= 400 ? 2 : 1
        return Array(repeating:GridItem(.flexible(),spacing:10,alignment:.top),count:count)
        #else
        return [GridItem(.adaptive(minimum:typeSize.isAccessibilitySize ? 280:145),spacing:10)]
        #endif
    }
    @ViewBuilder private var createButtons:some View {
        if store.person.canBook {Button{booking=true}label:{Label("Sopralluogo",systemImage:"plus").fixedSize().frame(maxWidth:.infinity)}.buttonStyle(PrimaryActionStyle())}
        Button{quickAssignment=true}label:{Label("Incarico",systemImage:"plus").fixedSize().frame(maxWidth:.infinity)}.buttonStyle(SecondaryActionStyle()).disabled(!store.isCloud)
    }
    private func homeLink(_ title:String,detail:String,symbol:String,destination:Destination,prominent:Bool=false,privateArea:Bool=false)->some View {
        let tile = VStack(alignment:.leading,spacing:8) {
            HStack {
                Image(systemName:symbol).font(.system(size:20,weight:.medium))
                Spacer()
                Image(systemName:privateArea ? "lock":"arrow.up.right").font(.system(size:12,weight:.medium))
            }.foregroundStyle(prominent ? Color.white:Brand.red)
            VStack(alignment:.leading,spacing:4) {
                Text(title).font(BrandFont.sized(17,relativeTo:.headline).weight(.bold)).tracking(-0.4)
                Text(detail).font(BrandFont.caption).foregroundStyle(prominent ? Color.white.opacity(0.9):Color.secondary)
            }.fixedSize(horizontal:false,vertical:true)
        }.padding(14).frame(maxWidth:.infinity,minHeight:86,alignment:.leading)
            .foregroundStyle(prominent ? Color.white:Brand.ink)
            .background(prominent ? Brand.red:Brand.surface,in:RoundedRectangle(cornerRadius:16,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:16,style:.continuous).stroke(prominent ? Color.clear:Brand.line.opacity(0.7),lineWidth:0.7))
            .contentShape(Rectangle())
        return Group {
            if [.practices,.agenda,.tasks,.officeCalendar,.technicalCalendar].contains(destination) {Button{openSection(destination)}label:{tile}.buttonStyle(.plain)}
            else {NavigationLink(value:destination){tile}.buttonStyle(.plain)}
        }.accessibilityLabel(title+", "+detail)
    }
}

struct HomeLaneView: View {
    @EnvironmentObject private var store: WorkspaceStore
    @Environment(\.dismiss) private var dismiss
    let lane: HomeLane
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    let tasks = lane.tasks(in: store.workspace, as: store.person)
                    let extras = lane.extras(in: store.workspace, as: store.person)
                    if tasks.isEmpty && extras.isEmpty { Panel { EmptyPanel(title: "Tutto in ordine", detail: "Nessun elemento in questa sezione.") } }
                    if lane == .blocked {
                        ForEach(store.workspace.practices.filter { p in tasks.contains { $0.practice == p.id } }) { p in
                            NavigationLink { PracticeView(id: p.id, section: .summary) } label: { Panel { VStack(alignment: .leading, spacing: 10) { Text(p.client).font(BrandFont.headline); ForEach(tasks.filter { $0.practice == p.id }) { task in Text("\(Person.label(task.assignee)) · \(task.blocked_reason.isEmpty ? task.shortTitle : task.blocked_reason)").font(BrandFont.subheadline).foregroundStyle(.secondary) }; Label("Apri le cose da fare", systemImage: "arrow.right").font(BrandFont.caption.weight(.semibold)).foregroundStyle(Brand.accent) } } }.buttonStyle(.plain)
                        }
                    } else { ForEach(tasks) { task in QuickTaskRow(task: task, client: store.workspace.practices.first { $0.id == task.practice }?.client ?? "") } }
                    ForEach(extras) { extra in
                        NavigationLink { PracticeView(id: extra.practice, section: .tasks) } label: { Panel { VStack(alignment: .leading, spacing: 8) { Label("Extra da approvare", systemImage: "plus.circle").font(BrandFont.caption.weight(.semibold)).foregroundStyle(Brand.accent); Text(store.workspace.practices.first { $0.id == extra.practice }?.client ?? "Pratica").font(BrandFont.headline); Text(extra.description).font(BrandFont.subheadline).foregroundStyle(.secondary) } } }.buttonStyle(.plain)
                    }
                }.padding(20).workspaceWidth(760).frame(maxWidth: .infinity)
            }.background(Brand.background).brandedNavigation().navigationTitle(lane.title)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { dismiss() } } }
                .safeAreaInset(edge: .bottom, spacing: 0) { ChecklistSaveBar() }
        }
        #if os(macOS)
        .frame(minWidth: 620, minHeight: 600)
        #endif
    }
}

struct EventCard: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo:.subheadline) private var timeWidth=56.0
    let event: AgendaEvent
    @EnvironmentObject private var store:WorkspaceStore
    @State private var internalEvent:CalendarItem?
    @State private var reminder:Reminder?
    var body: some View {
        Group {
            if let id=event.practiceID { NavigationLink { PracticeView(id:id) } label:{content}.buttonStyle(.plain) } else if let item=store.workspace.calendar.first(where:{"calendar-"+$0.id == event.id}) {Button{internalEvent=item}label:{content}.buttonStyle(.plain)}
            else if let item=store.workspace.reminders.first(where:{"quick-"+$0.id == event.id}) {Button{reminder=item}label:{content}.buttonStyle(.plain)}
            else {content}
        }.sheet(item:$internalEvent){CalendarEntryView(item:$0,date:event.starts,scope:$0.scope)}.sheet(item:$reminder){ReminderDetail(id:$0.id)}
    }
    private var content: some View {
        Panel {
            HStack(alignment:.top,spacing:14) {
                VStack(spacing:3) {
                    Text(event.starts,format:.dateTime.hour().minute()).font(BrandFont.subheadline.bold()).monospacedDigit()
                    Text(event.starts,format:.dateTime.day().month(.abbreviated)).font(BrandFont.caption2).foregroundStyle(.secondary)
                }.frame(width:timeWidth)
                RoundedRectangle(cornerRadius:3).fill(Color(hex:event.colorHex)).frame(width:3)
                VStack(alignment:.leading,spacing:7) {
                    if typeSize > .xLarge {VStack(alignment:.leading,spacing:4){Eyebrow(title:event.kind);Text(Person.label(event.person)).font(BrandFont.caption.weight(.semibold))}}
                    else {HStack {Eyebrow(title:event.kind);Spacer();Text(Person.label(event.person)).font(BrandFont.caption.weight(.semibold))}}
                    Text(event.title).font(BrandFont.headline)
                    Text(event.detail).font(BrandFont.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                    if !event.special.isEmpty {Label(event.special,systemImage:"exclamationmark.circle").font(BrandFont.caption).foregroundStyle(.secondary)}
                }
            }.fixedSize(horizontal:false,vertical:true)
        }
    }
}
struct TaskCard: View {
    let task: WorkTask
    let client: String
    var body: some View {
        Panel {
            VStack(alignment:.leading,spacing:12) {
                HStack { if !client.isEmpty {Text(client).font(BrandFont.caption.weight(.semibold)).foregroundStyle(.secondary)}; Spacer(minLength:0); TaskBadge(task:task) }
                HStack(alignment:.top,spacing:12) {
                    Image(systemName:task.done==1 ? "checkmark.circle" : "circle").font(BrandFont.title3).foregroundStyle(task.state=="ready" ? Brand.accent : Color.secondary)
                    Text(task.title).font(BrandFont.subheadline.weight(.semibold)).multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                    Spacer(minLength:0);Image(systemName:"chevron.right").font(BrandFont.caption).foregroundStyle(.secondary)
                }
                HStack { Label(Person.label(task.assignee),systemImage:"person"); Spacer(); if let date=RomeDate.parse(task.due) { Text(date,format:.dateTime.day().month(.abbreviated)).foregroundStyle(task.overdue ? Brand.accent : Color.secondary) } }.font(BrandFont.caption).foregroundStyle(.secondary)
                if !task.blocked_reason.isEmpty { Text(task.blocked_reason).font(BrandFont.caption).foregroundStyle(Brand.accent) }
                else if let wait=task.waits.first { Text("Prima serve: \(Person.label(wait.assignee)) · \(wait.title)").font(BrandFont.caption).foregroundStyle(.secondary).lineLimit(2) }
            }
        }
    }
}
