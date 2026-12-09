import SwiftUI
import TuttofareCore

private struct CalendarRoute:Identifiable {
    let id=UUID();var item:CalendarItem?;var date:Date;var scope:String
}
private struct AgendaBookingRoute:Identifiable {let id=UUID();let confirmed:Bool;let date:Date}
struct AgendaView:View {
    @EnvironmentObject private var store:WorkspaceStore
    init(initialScope:String="Clienti"){_scope=State(initialValue:initialScope=="Ufficio" ? "Ufficio":"Clienti")}
    @State private var date=Date()
    @State private var mode="Settimana"
    @State private var person="Tutti"
    @State private var scope="Clienti"
    @State private var loaded=false
    @State private var settings=CalendarPreferences()
    @State private var preferences=false
    @State private var calendarRoute:CalendarRoute?
    @State private var eventEdit:AgendaEditRoute?
    @State private var booking:AgendaBookingRoute?
    @State private var chooseCreation=false
    @State private var practiceID:String?
    @State private var reminder:Reminder?
    @State private var showAllHours=false
    @State private var showCompleted=false
    @State private var dayTimeline=false
    private var creationScope:String {"office"}
    private var filtered:[AgendaEvent] {Agenda.events(in:store.workspace,includeCompleted:showCompleted).filter{(person=="Tutti" || $0.person==person) && Agenda.matches($0,scope:scope)}}
    private var days:[Date] {
        let start=mode=="Settimana" ? (RomeDate.calendar.dateInterval(of:.weekOfYear,for:date)?.start ?? date):RomeDate.calendar.startOfDay(for:date)
        return (0..<(mode=="Settimana" ? (settings.weekend ? 7:5):1)).compactMap{RomeDate.calendar.date(byAdding:.day,value:$0,to:start)}
    }
    private var firstHour:Int {showAllHours ? 0:settings.start_hour}
    private var lastHour:Int {showAllHours ? 24:settings.end_hour}
    var body:some View {
        VStack(spacing:0) {
            ScrollView(.horizontal,showsIndicators:false){HStack(spacing:8){
                calendarChoice("Clienti e impegni","Clienti")
                if store.person != .ale {calendarChoice("Ufficio · riservato","Ufficio")}
            }.padding(.horizontal,14).padding(.vertical,8)}.background(Brand.surface)
            if scope == "Ufficio" {
                HStack{Label("Solo Mattia e Fabi · scadenze, pagamenti e controlli",systemImage:"lock").font(BrandFont.caption).foregroundStyle(.secondary);Spacer()}.padding(.horizontal,18).background(Brand.surface)
            }
            #if os(macOS)
            desktopControls
            #else
            if mode=="Settimana" {compactControls} else {controls}
            #endif
            if mode=="Settimana" {week}
            else if mode=="Mese" {month}
            else if mode=="Lista" {list}
            else if mode=="Giorno" && !dayTimeline {dayCards}
            else {timeGrid}
        }.background(Brand.background).brandedNavigation().navigationTitle(scope == "Ufficio" ? "Calendario Ufficio":"Appuntamenti")
            .toolbar {
                ToolbarItem {Button {preferences=true}label:{Image(systemName:"slider.horizontal.3")}.accessibilityLabel("Personalizza agenda")}
                ToolbarItem {Menu {
                    if store.isCloud {Button("Impegno semplice · senza cliente"){calendarRoute=CalendarRoute(date:date,scope:"team")}}
                    if store.person.canBook {Button("Fissa sopralluogo cliente"){booking=AgendaBookingRoute(confirmed:false,date:date)};Button("Intervento già confermato"){booking=AgendaBookingRoute(confirmed:true,date:date)}}
                    if store.isCloud && store.person != .ale {Button("Scadenza o nota Ufficio"){calendarRoute=CalendarRoute(date:date,scope:"office")}}
                }label:{Label("Nuovo",systemImage:"plus")}}
            }
            .onAppear {if !loaded {loaded=true;if let saved=store.workspace.calendar_preferences {settings=saved;mode=saved.view}else{
                #if os(macOS)
                mode="Settimana"
                #endif
            }}}
            .confirmationDialog("Cosa vuoi inserire?",isPresented:$chooseCreation,titleVisibility:.visible){
                Button("Impegno semplice · senza cliente"){calendarRoute=CalendarRoute(date:date,scope:"team")}
                if store.person.canBook {Button("Sopralluogo cliente"){booking=AgendaBookingRoute(confirmed:false,date:date)};Button("Lavoro già confermato"){booking=AgendaBookingRoute(confirmed:true,date:date)}}
                Button("Annulla",role:.cancel){}
            }
            .sheet(isPresented:$preferences){CalendarPreferencesView(settings:settings){settings=$0;mode=$0.view}}
            .sheet(item:$eventEdit){AgendaEventEditor(event:$0.event,date:$0.date)}
            .sheet(item:$calendarRoute){CalendarEntryView(item:$0.item,date:$0.date,scope:$0.scope)}
            .sheet(item:$booking){route in BookingView(confirmed:route.confirmed,date:route.date){practiceID=$0}}
            .sheet(item:$reminder){ReminderDetail(id:$0.id)}
            .navigationDestination(isPresented:Binding(get:{practiceID != nil},set:{if !$0 {practiceID=nil}})){if let practiceID {PracticeView(id:practiceID)}}
    }
    private func createAt(_ newDate:Date) {date=newDate;if scope=="Ufficio" && store.person != .ale {calendarRoute=CalendarRoute(date:newDate,scope:"office")}else {chooseCreation=true}}
    private func calendarChoice(_ label:String,_ value:String)->some View {
        Button{scope=value;person="Tutti"}label:{Text(label).font(BrandFont.subheadline.weight(.semibold)).padding(.horizontal,16).frame(minHeight:38).foregroundStyle(scope == value ? Color.white:Brand.ink).background(scope == value ? Brand.ink:Brand.muted,in:Capsule())}.buttonStyle(.plain).accessibilityAddTraits(scope == value ? .isSelected:[])
    }
    #if os(macOS)
    private var desktopControls:some View {
        VStack(alignment:.leading,spacing:10) {
            HStack(spacing:12) {
                Button {move(-1)} label:{Image(systemName:"chevron.left")}.accessibilityLabel("Periodo precedente")
                ConfirmedDatePicker("Data",selection:$date,dateOnly:true,compact:true).fixedSize()
                Button {move(1)} label:{Image(systemName:"chevron.right")}.accessibilityLabel("Periodo successivo")
                Button("Oggi"){date=Date()}
                Spacer(minLength:10)
                Picker("Vista",selection:$mode){ForEach(["Giorno","Settimana","Mese","Lista"],id:\.self){Text($0)}}.labelsHidden().frame(width:130)
                Menu {
                    Picker("Persona",selection:$person){Text("Tutte le persone").tag("Tutti");ForEach(Person.allCases){Text($0.displayName).tag($0.rawValue)}}
                    Picker("Calendario",selection:$scope){Text("Clienti").tag("Clienti");if store.person != .ale {Text("Ufficio · riservato").tag("Ufficio")}}
                    Toggle("Mostra completati",isOn:$showCompleted)
                    Toggle("Mostra tutte le 24 ore",isOn:$showAllHours)
                }label:{Label("Filtri",systemImage:"line.3.horizontal.decrease")}.fixedSize()
                if mode=="Giorno" {Button{dayTimeline.toggle()}label:{Image(systemName:dayTimeline ? "list.bullet":"clock")}.accessibilityLabel(dayTimeline ? "Vista appuntamenti":"Vista oraria")}
            }.controlSize(.large)
            HStack(spacing:14){legend("Mattia",settings.mattia);legend("Ale",settings.ale);legend("Fabi",settings.fabiColor);legend("Da assegnare / speciale",settings.special);Spacer();if person != "Tutti" || scope != "Tutti" {Text([person,scope].filter{$0 != "Tutti"}.joined(separator:" · ")).font(BrandFont.caption).foregroundStyle(.secondary)}}
        }.padding(.horizontal,20).padding(.vertical,12).background(Brand.surface)
    }
    #endif
    private var controls:some View {
        VStack(spacing:12) {
            HStack {
                Button {move(-1)}label:{Image(systemName:"chevron.left").frame(width:38,height:44)}.accessibilityLabel("Periodo precedente")
                ConfirmedDatePicker("Data",selection:$date,dateOnly:true,compact:true)
                Button {move(1)}label:{Image(systemName:"chevron.right").frame(width:38,height:44)}.accessibilityLabel("Periodo successivo")
                Spacer(minLength:0);Button("Oggi"){date=Date()}.buttonStyle(SecondaryActionStyle())
            }
            Picker("Vista",selection:$mode){ForEach(["Giorno","Settimana","Mese","Lista"],id:\.self){Text($0)}}.pickerStyle(.segmented)
            HStack {
                Menu {Picker("Persona",selection:$person){Text("Tutte le persone").tag("Tutti");ForEach(Person.allCases){Text($0.displayName).tag($0.rawValue)}}}label:{Label(person=="Tutti" ? "Persone":person,systemImage:"person.2")}
                Spacer(minLength:8)
                Menu {Picker("Calendario",selection:$scope){Text("Clienti").tag("Clienti");if store.person != .ale {Text("Ufficio · riservato").tag("Ufficio")}};Toggle("Mostra eventi interni completati",isOn:$showCompleted)}label:{Label(scope=="Tutti" ? "Calendari":scope,systemImage:"line.3.horizontal.decrease")}
            }.font(BrandFont.subheadline).buttonStyle(SecondaryActionStyle())
            if mode != "Settimana" {HStack(spacing:12){legend("Mattia",settings.mattia);legend("Ale",settings.ale);legend("Da assegnare / speciale",settings.special);Spacer(minLength:0);if mode=="Giorno" {Button{dayTimeline.toggle()}label:{Image(systemName:dayTimeline ? "list.bullet":"clock")}.accessibilityLabel(dayTimeline ? "Vista appuntamenti":"Vista oraria")};if mode=="Giorno" && dayTimeline {Button(showAllHours ? "Orari di lavoro":"24 ore"){showAllHours.toggle()}.font(BrandFont.caption)}}}
        }.padding(.horizontal,16).padding(.vertical,12).background(Brand.surface).overlay(alignment:.bottom){Divider()}
    }
    private var compactControls:some View {
        VStack(spacing:6) {
            HStack(spacing:4) {
                Button {move(-1)}label:{Image(systemName:"chevron.left").frame(width:36,height:44)}.accessibilityLabel("Settimana precedente")
                ConfirmedDatePicker("Data",selection:$date,dateOnly:true,compact:true)
                Button {move(1)}label:{Image(systemName:"chevron.right").frame(width:36,height:44)}.accessibilityLabel("Settimana successiva")
                Spacer(minLength:0)
                Button("Oggi"){date=Date()}.font(BrandFont.subheadline.weight(.semibold)).frame(minWidth:44,minHeight:44)
            }
            HStack {
                Menu {Picker("Vista",selection:$mode){ForEach(["Giorno","Settimana","Mese","Lista"],id:\.self){Text($0)}}}label:{Label(mode,systemImage:"chevron.down").font(BrandFont.subheadline.weight(.semibold))}.frame(minHeight:36)
                Spacer()
                Menu {
                    Picker("Persona",selection:$person){Text("Tutte le persone").tag("Tutti");ForEach(Person.allCases){Text($0.displayName).tag($0.rawValue)}}
                    Picker("Calendario",selection:$scope){Text("Clienti").tag("Clienti");if store.person != .ale {Text("Ufficio · riservato").tag("Ufficio")}}
                    Toggle("Mostra completati",isOn:$showCompleted)
                    Toggle("Mostra tutte le 24 ore",isOn:$showAllHours)
                }label:{Label(person=="Tutti" && scope=="Tutti" ? "Filtri" : [person,scope].filter{$0 != "Tutti"}.joined(separator:" · "),systemImage:"line.3.horizontal.decrease").font(BrandFont.caption.weight(.semibold))}.frame(minHeight:36)
            }
            HStack(spacing:10){legend("Mattia",settings.mattia);legend("Ale",settings.ale);legend("Fabi",settings.fabiColor);legend("Da assegnare / speciale",settings.special);Spacer(minLength:0)}.padding(.bottom,5)
        }.padding(.horizontal,14).padding(.top,4).background(Brand.surface)
    }
    private var week:some View {
        WeekCalendarGrid(days:days,events:filtered,settings:settings,allHours:showAllHours,canCreate:store.isCloud && (scope != "Ufficio" || store.person != .ale),open:open,selectDay:{date=$0;mode="Giorno"},create:{createAt($0)},move:{eventEdit=AgendaEditRoute(event:$0,date:$1)})
    }
    private var dayHeading:some View {
        HStack(alignment:.center) {
            VStack(alignment:.leading,spacing:4) {
                Text(date,format:.dateTime.weekday(.wide)).font(BrandFont.title2.bold())
                Text(date,format:.dateTime.day().month(.wide)).font(BrandFont.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength:8)
            Text("\(dayEvents(date).count)").font(BrandFont.title2.bold()).monospacedDigit().foregroundStyle(Brand.accent).frame(minWidth:46,minHeight:46).background(Brand.tint,in:RoundedRectangle(cornerRadius:15))
        }.accessibilityElement(children:.combine)
    }
    private var timeGrid:some View {WeekCalendarGrid(days:days,events:filtered,settings:settings,allHours:showAllHours,canCreate:store.isCloud,open:open,selectDay:{date=$0;dayTimeline=false},create:{createAt($0)},move:{eventEdit=AgendaEditRoute(event:$0,date:$1)})}
    private func gridDay(_ day:Date,width:CGFloat)->some View {
        ZStack(alignment:.topLeading) {
            VStack(spacing:0){ForEach(firstHour..<lastHour,id:\.self){hour in
                Button {let d=RomeDate.calendar.date(bySettingHour:hour,minute:0,second:0,of:day) ?? day;createAt(d)}label:{Rectangle().fill(Brand.surface.opacity(0.5)).overlay(alignment:.top){Rectangle().fill(Brand.line).frame(height:1)}}.buttonStyle(.plain).disabled(!store.isCloud).frame(height:72).accessibilityLabel("Nuovo appuntamento alle \(hour)")
            }}.frame(width:width)
            ForEach(CalendarLayout.blocks(filtered,day:day,startHour:firstHour,endHour:lastHour)){block in
                let w=(width-6)/CGFloat(block.columns)
                Button {open(block.event)}label:{
                    VStack(alignment:.leading,spacing:3){
                        Text(block.event.title).font(block.duration<30 ? .caption2.weight(.semibold):.caption.weight(.bold)).lineLimit(block.duration>=60 ? 2:1)
                        if block.duration>=45 {Text(timeRange(block.event)).font(BrandFont.caption2).monospacedDigit().lineLimit(1)}
                        if block.duration>=75 {Text(block.event.kind+" · "+Person.label(block.event.person)).font(BrandFont.caption2).lineLimit(1)}
                        if block.duration>=110 {Text(block.event.detail).font(BrandFont.caption2).lineLimit(2)}
                    }.padding(block.duration<20 ? 2:7).frame(width:w-3,height:max(17,block.duration*1.2-2),alignment:.topLeading).clipped().foregroundStyle(contrast(color(block.event))).background(Color(hex:color(block.event)),in:RoundedRectangle(cornerRadius:9,style:.continuous))
                }.buttonStyle(.plain).offset(x:CGFloat(block.column)*w+3,y:block.topMinutes*1.2).accessibilityLabel(block.event.title+", "+Person.label(block.event.person)+", "+block.event.starts.formatted(date:.abbreviated,time:.shortened))
            }
        }.frame(width:width,height:Double(lastHour-firstHour)*72).overlay(alignment:.trailing){Rectangle().fill(Brand.line).frame(width:1)}
    }
    private var month:some View {
        let start=RomeDate.calendar.dateInterval(of:.month,for:date)!.start
        let offset=(RomeDate.calendar.component(.weekday,from:start)+5)%7
        let first=RomeDate.calendar.date(byAdding:.day,value:-offset,to:start)!
        return ScrollView {
            VStack(spacing:8){HStack{ForEach(["Lun","Mar","Mer","Gio","Ven","Sab","Dom"],id:\.self){Text($0).font(BrandFont.caption).frame(maxWidth:.infinity)}}
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:4),count:7),spacing:4){ForEach(0..<42,id:\.self){index in
                    let day=RomeDate.calendar.date(byAdding:.day,value:index,to:first)!,events=dayEvents(day)
                    Button {date=day;mode="Giorno"}label:{VStack(alignment:.leading,spacing:5){Text(day,format:.dateTime.day()).font(BrandFont.subheadline.weight(.semibold)).foregroundStyle(RomeDate.calendar.isDateInToday(day) ? Brand.accent:.primary);ForEach(events.prefix(2)){event in Text(event.title).font(.system(size:10)).lineLimit(1).padding(3).frame(maxWidth:.infinity,alignment:.leading).background(Color(hex:color(event)).opacity(0.15),in:RoundedRectangle(cornerRadius:3))};if events.count>2 {Text("+\(events.count-2)").font(BrandFont.caption2)};Spacer(minLength:0)}.padding(6).frame(maxWidth:.infinity,minHeight:105,maxHeight:105,alignment:.topLeading).background(Brand.surface,in:RoundedRectangle(cornerRadius:BrandRadius.card)).opacity(RomeDate.calendar.isDate(day,equalTo:date,toGranularity:.month) ? 1:0.45)}.buttonStyle(.plain)
                }}
            }.padding(12)
        }
    }
    private var dayCards:some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:18){
                dayHeading
                if dayEvents(date).isEmpty {Panel{EmptyPanel(title:"Una giornata libera",detail:"Gli appuntamenti di questo giorno compariranno qui. Usa + per fissarne uno.",symbol:"calendar")}}
                ForEach(dayEvents(date)){event in calendarCard(event)}
            }.padding(20).workspaceWidth(900).frame(maxWidth:.infinity)
        }
    }
    private var list:some View {
        let start=RomeDate.calendar.startOfDay(for:date),end=RomeDate.calendar.date(byAdding:.day,value:30,to:start)!
        let events=filtered.filter{$0.ends>start && $0.starts<end}
        let groups=Dictionary(grouping:events){RomeDate.calendar.startOfDay(for:$0.starts)}
        return ScrollView {LazyVStack(alignment:.leading,spacing:16){
            PageIntro(symbol:"calendar",title:"I prossimi appuntamenti",detail:"I prossimi 30 giorni, ordinati per data.")
            if events.isEmpty{Panel{EmptyPanel(title:"Nessun appuntamento",detail:"Cambia il periodo o i filtri.",symbol:"calendar")}}
            ForEach(groups.keys.sorted(),id:\.self){day in Text(day,format:.dateTime.weekday(.wide).day().month()).font(BrandFont.headline).padding(.top,10);ForEach(groups[day] ?? []){event in calendarCard(event)}}
        }.padding(20).workspaceWidth(900).frame(maxWidth:.infinity)}
    }
    private func timeRange(_ event:AgendaEvent)->String {
        if event.allDay || !RomeDate.calendar.isDate(event.starts,inSameDayAs:event.ends){return event.scheduleLabel}
        let f=DateFormatter();f.locale=Locale(identifier:"it_IT");f.timeZone=RomeDate.calendar.timeZone;f.dateFormat="HH:mm"
        return f.string(from:event.starts)+" – "+f.string(from:event.ends)
    }
    private func calendarCard(_ event:AgendaEvent)->some View {
        Button{open(event)}label:{
            HStack(alignment:.top,spacing:14){
                RoundedRectangle(cornerRadius:3).fill(Color(hex:color(event))).frame(width:5)
                VStack(alignment:.leading,spacing:12){
                    HStack(alignment:.top){Text(timeRange(event)).font(BrandFont.headline).monospacedDigit();Spacer(minLength:8);Text(Person.label(event.person)).font(BrandFont.caption.bold()).padding(.horizontal,10).padding(.vertical,6).foregroundStyle(contrast(color(event))).background(Color(hex:color(event)),in:Capsule())}
                    VStack(alignment:.leading,spacing:6){Text(event.title).font(BrandFont.title3.bold());Text(event.detail).font(BrandFont.subheadline).foregroundStyle(.secondary).lineLimit(3)}
                    HStack{Label(event.kind,systemImage:event.kind=="Sopralluogo" ? "camera":"calendar").font(BrandFont.caption.weight(.medium));Spacer();Image(systemName:"arrow.up.right").font(BrandFont.caption).foregroundStyle(.secondary)}
                    if !event.special.isEmpty{Label(event.special,systemImage:"exclamationmark.circle").font(BrandFont.caption).foregroundStyle(.secondary)}
                }
            }.padding(18).background(Brand.surface,in:RoundedRectangle(cornerRadius:BrandRadius.card)).overlay(RoundedRectangle(cornerRadius:BrandRadius.card).stroke(Brand.line,lineWidth:0.7)).shadow(color:.black.opacity(0.025),radius:10,x:0,y:4)
        }.buttonStyle(.plain)
    }
    private func dayEvents(_ day:Date)->[AgendaEvent]{let end=RomeDate.calendar.date(byAdding:.day,value:1,to:RomeDate.calendar.startOfDay(for:day))!;return filtered.filter{$0.starts<end && $0.ends>RomeDate.calendar.startOfDay(for:day)}}
    private func open(_ event:AgendaEvent) {
        if event.id.hasPrefix("visit-") {practiceID=event.practiceID}
        else {eventEdit=AgendaEditRoute(event:event,date:event.starts)}
    }
    private func move(_ step:Int){date=RomeDate.calendar.date(byAdding:mode=="Mese" ? .month:.day,value:step*(mode=="Settimana" ? 7:mode=="Lista" ? 30:1),to:date) ?? date}
    private func color(_ event:AgendaEvent)->String {event.person.isEmpty || !event.special.isEmpty ? settings.special:event.person=="Ale" ? settings.ale:event.person=="Mattia" ? settings.mattia:settings.fabiColor}
    private func contrast(_ hex:String)->Color {let n=UInt64(hex,radix:16) ?? 0;let red=Double((n>>16)&255);let green=Double((n>>8)&255);let blue=Double(n&255);let light=red*0.299+green*0.587+blue*0.114;return light>160 ? .black:.white}
    private func legend(_ title:String,_ hex:String)->some View {HStack(spacing:5){Circle().fill(Color(hex:hex)).frame(width:8,height:8);Text(title).font(BrandFont.caption2)}}
}

struct CalendarEntryView:View {
    @EnvironmentObject private var store:WorkspaceStore
    let item:CalendarItem?
    let linkedReminder:String?
    let scope:String
    @State private var id=UUID().uuidString
    @State private var change=UUID().uuidString
    @State private var title=""
    @State private var notes=""
    @State private var special=""
    @State private var assignee="Mattia"
    @State private var period:CalendarPeriod
    @State private var repeating=false
    @State private var weekdays:Set<Int>=[]
    @State private var until:Date
    @State private var loaded=false
    init(item:CalendarItem?=nil,date:Date,scope:String,linkedReminder:String?=nil){
        self.item=item;self.scope=scope;self.linkedReminder=linkedReminder ?? item?.linked_reminder
        _period=State(initialValue:CalendarPeriod(start:date,minutes:item?.duration_minutes ?? 60,allDay:item?.all_day==true))
        _until=State(initialValue:RomeDate.calendar.date(byAdding:.month,value:6,to:date)!)
    }
    var body:some View {
        OperationForm(title:item == nil ? (scope=="office" ? "Nota Ufficio":"Impegno semplice"):"Modifica questa data",valid:!title.clean.isEmpty && period.valid && (!repeating || !weekdays.isEmpty),save:{await save()}) {
            Section {
                TextField(scope=="office" ? "Es. Pagamento fornitore *":"Es. Cologno *",text:$title).font(BrandFont.title3)
                Picker("Per chi",selection:$assignee){if scope=="team" {Text("Da assegnare · grigio").tag("")};ForEach(CalendarAccess.people(in:scope,for:store.person)){Text($0.displayName).tag($0.rawValue)}}
                Text(scope=="office" ? "Riservato a Mattia e Fabi. Non occupa il calendario clienti.":"Nessun cliente da compilare. Compare tra gli appuntamenti della persona scelta.").font(BrandFont.caption).foregroundStyle(.secondary)
            }
            Section("Quando") {CalendarPeriodPicker(value:$period)}
            if item == nil {
                Section("Ripetizione") {
                    Toggle("Ripeti ogni settimana",isOn:$repeating)
                    if repeating {
                        HStack(spacing:4){ForEach(1...7,id:\.self){day in
                            Button {if weekdays.contains(day){weekdays.remove(day)}else{weekdays.insert(day)}}label:{Text(["L","M","M","G","V","S","D"][day-1]).font(BrandFont.subheadline.bold()).frame(maxWidth:.infinity,minHeight:44).foregroundStyle(weekdays.contains(day) ? .white:Brand.ink).background(weekdays.contains(day) ? Brand.red:Brand.muted,in:RoundedRectangle(cornerRadius:12))}.buttonStyle(.plain).accessibilityLabel(["Lunedì","Martedì","Mercoledì","Giovedì","Venerdì","Sabato","Domenica"][day-1]).accessibilityAddTraits(weekdays.contains(day) ? .isSelected:[])
                        }}
                        ConfirmedDatePicker("Ripeti fino al · incluso",selection:$until,dateOnly:true)
                        Text("Scegli anche più giorni, per esempio martedì e venerdì. Gli appuntamenti vengono creati fino alla data indicata, entro un anno.").font(BrandFont.caption).foregroundStyle(.secondary)
                    }
                }
            } else if let until=item?.repeat_until {Section{Label("Parte di una serie fino al "+until,systemImage:"repeat");Text("Qui modifichi soltanto questa data. Per fermare le ripetizioni, usa «Cancella questa e le successive» nel dettaglio.").font(BrandFont.caption)}}
            Section("Dettagli facoltativi") {TextField("Luogo, indicazioni e note",text:$notes,axis:.vertical).lineLimit(2...5);TextField("Condizioni particolari · colore grigio",text:$special,axis:.vertical)}
            if let linkedReminder {Section("Incarico da controllare"){OfficeAssignmentLink(id:linkedReminder)}}
        }.onAppear {
            guard !loaded else{return};loaded=true
            if let item {title=item.title;notes=item.notes;special=item.special_notes;assignee=item.assignee}
            else {
                assignee=CalendarAccess.people(in:scope,for:store.person).contains(store.person) ? store.person.rawValue:(CalendarAccess.people(in:scope,for:store.person).first?.rawValue ?? store.person.rawValue)
                weekdays=[(RomeDate.calendar.component(.weekday,from:period.start)+5)%7+1]
                if let linkedReminder,let r=store.workspace.reminders.first(where:{$0.id==linkedReminder}){title="Controlla: "+r.title;notes="Verificare con "+Person.label(r.recipient)+" che l’incarico sia stato eseguito."}
            }
        }
    }
    private func save()async ->Bool {
        var data=period.data
        data.merge(["scope":scope,"assignee":assignee,"title":title,"notes":notes,"special":special,"linked_reminder":linkedReminder ?? "","repeat_days":repeating ? weekdays.sorted().map(String.init).joined(separator:","):"","repeat_until":repeating ? PersonalAgenda.day(until):""]){_,new in new}
        return await store.perform("tf_calendar",id:item?.id ?? id,changeID:change,version:item?.version ?? 0,action:"save",data:data)
    }
}
struct CalendarPreferencesView:View {
    @EnvironmentObject private var store:WorkspaceStore
    @State var settings:CalendarPreferences
    let changed:(CalendarPreferences)->Void
    var body:some View {
        OperationForm(title:"Personalizza agenda",valid:settings.end_hour>settings.start_hour,save:{if store.isCloud {guard await store.savePreferences(settings) else{return false}};changed(settings);return true}) {
            Section("Vista e orari"){Picker("Vista iniziale",selection:$settings.view){ForEach(["Giorno","Settimana","Mese","Lista"],id:\.self){Text($0)}};Picker("Dalle",selection:$settings.start_hour){ForEach(0..<23,id:\.self){Text("\($0):00")}};Picker("Alle",selection:$settings.end_hour){ForEach(1...24,id:\.self){Text("\($0):00")}};Toggle("Mostra weekend nella griglia settimanale",isOn:$settings.weekend)}
            Section("I tuoi colori"){ColorPicker("Mattia",selection:binding(\.mattia),supportsOpacity:false);ColorPicker("Ale",selection:binding(\.ale),supportsOpacity:false);ColorPicker("Fabi",selection:binding(\.fabiColor),supportsOpacity:false);ColorPicker("Condizioni particolari",selection:binding(\.special),supportsOpacity:false)}
            Section {Text("Queste preferenze riguardano soltanto il tuo account.").font(BrandFont.caption).foregroundStyle(.secondary)}
        }
    }
    private func binding(_ key:WritableKeyPath<CalendarPreferences,String>)->Binding<Color>{Binding(get:{Color(hex:settings[keyPath:key])},set:{color in
        #if os(macOS)
        let c=NSColor(color).usingColorSpace(.sRGB) ?? .black;let r=c.redComponent,g=c.greenComponent,b=c.blueComponent
        #else
        var r:CGFloat=0,g:CGFloat=0,b:CGFloat=0,a:CGFloat=0;UIColor(color).getRed(&r,green:&g,blue:&b,alpha:&a)
        #endif
        settings[keyPath:key]=String(format:"%02X%02X%02X",Int(r*255),Int(g*255),Int(b*255))
    })}
}
