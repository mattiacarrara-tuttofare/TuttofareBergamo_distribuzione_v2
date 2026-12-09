import SwiftUI
import TuttofareCore

struct TeamPresenceView:View {
    @EnvironmentObject private var store:WorkspaceStore
    @ObservedObject private var location=WorkLocationService.shared
    @State private var understood=false
    @State private var practice=""
    var body:some View {
        ScrollView{VStack(alignment:.leading,spacing:20){
            #if os(iOS)
            if store.workspace.actor.role != "office" {Panel{VStack(alignment:.leading,spacing:14){
                Label(location.sharing ? "Stai condividendo la posizione":"Il tuo turno",systemImage:location.sharing ? "location.fill":"location.slash").font(BrandFont.headline)
                Text("Solo dalle 08:00 alle 18:00. Mattia vede l’ultima posizione e il suo orario, senza uno storico degli spostamenti. Ferma la condivisione quando fai una pausa o termini il lavoro.").font(BrandFont.subheadline).foregroundStyle(.secondary)
                if location.sharing {
                    Button("Pausa / termina condivisione"){Task{await store.setTurn("stop")}}.buttonStyle(PrimaryActionStyle())
                    PracticeSelector(selected:$practice)
                    HStack{stateButton("In viaggio","travel");stateButton("Arrivato","onsite")}
                    stateButton("Intervento terminato","finished")
                    Text("Lo stato aggiorna il coordinamento del team; non chiude la pratica né sostituisce il rapporto.").font(BrandFont.caption).foregroundStyle(.secondary)
                } else {
                    if !location.authorized {Button("Consenti la posizione"){location.permission()}.buttonStyle(SecondaryActionStyle())}
                    Toggle("Ho letto: condivido con Mattia durante il turno",isOn:$understood).font(BrandFont.subheadline)
                    Button("Inizia turno e condividi"){Task{await store.setTurn("start",data:["ack":"true"])}}.buttonStyle(PrimaryActionStyle()).disabled(!understood || !location.authorized || !store.isCloud || store.isBusy)
                    Text("Per le mattine successive puoi attivare Turno automatico qui sotto. Se il telefono interrompe l’app, riaprila e controlla lo stato.").font(BrandFont.caption).foregroundStyle(.secondary)
                }
                if let issue=location.problem{Text(issue).font(BrandFont.caption).foregroundStyle(Brand.accent)}
            }};AutomaticTurnPanel()}
            #endif
            if store.person == .mattia {
                Text("Dove si trova il team").font(BrandFont.title2.bold())
                Text("La posizione aiuta a coordinare gli interventi. Un aggiornamento mancante non dimostra un ritardo.").font(BrandFont.subheadline).foregroundStyle(.secondary)
            }
            TimelineView(.periodic(from:.now,by:30)){context in
                VStack(spacing:14){ForEach(store.workspace.presence ?? []){item in
                    Panel{VStack(alignment:.leading,spacing:10){
                        HStack{Text(Person.label(item.name)).font(BrandFont.headline);Spacer();StatusPill(text:item.active && (RomeDate.parse(item.expires_at) ?? .distantPast)>context.date ? item.label:"Fuori condivisione")}
                        if let client=store.workspace.practices.first(where:{$0.id==item.practice}) {Text(client.surnameFirst).font(BrandFont.subheadline)}
                        if item.isCurrent(context.date),let latitude=item.latitude,let longitude=item.longitude,let url=URL(string:"https://maps.apple.com/?ll=\(latitude),\(longitude)") {Link(destination:url){Label("Apri l’ultima posizione in Mappe",systemImage:"map")}.buttonStyle(SecondaryActionStyle())}
                        else {Label("Posizione attuale non disponibile",systemImage:"location.slash").font(BrandFont.subheadline).foregroundStyle(.secondary)}
                        if let date=RomeDate.parse(item.captured_at){Text("Ultimo aggiornamento: "+date.formatted(.dateTime.day().month(.abbreviated).hour().minute())).font(BrandFont.caption).foregroundStyle(.secondary)}
                    }}
                }}
            }
            if !store.isCloud {EmptyPanel(title:"Accedi al cloud",detail:"La dimostrazione non raccoglie posizioni.",symbol:"location.slash")}
        }.padding(20).workspaceWidth(900)}.background(Brand.background).brandedNavigation().navigationTitle(store.person == .mattia ? "Team in giro":"Il mio turno")
        .task{if store.isCloud{await store.refresh(quiet:true)}}
    }
    private func stateButton(_ text:String,_ state:String)->some View {Button(text){Task{await store.setTurn("status",data:["state":state,"practice":practice])}}.buttonStyle(SecondaryActionStyle()).disabled(!store.isCloud || store.isBusy)}
}

#if os(iOS)
private struct AutomaticTurnPanel:View {
    @EnvironmentObject private var store:WorkspaceStore
    @ObservedObject private var automation=WorkdayAutomation.shared
    @ObservedObject private var location=WorkLocationService.shared
    @State private var days:Set<Int>=[1,2,3,4,5]
    @State private var understood=false
    @State private var notifications=false
    private let labels=["Lun","Mar","Mer","Gio","Ven","Sab","Dom"]
    var body:some View {
        Panel{VStack(alignment:.leading,spacing:14){
            HStack{Text("Turno automatico").font(BrandFont.headline);Spacer();StatusPill(text:automation.grant == nil ? "Da attivare":"Programmato")}
            Text("Lunedì–venerdì, 08:00–18:00 · ora italiana. Nessuna pausa automatica. La condivisione aiuta Mattia a coordinare gli interventi. Il telefono indica quando viene usata la posizione.").font(BrandFont.subheadline).foregroundStyle(.secondary)
            if let value=automation.grant {
                Text(value.days.sorted().map{labels[$0-1]}.joined(separator:" · ")).font(BrandFont.headline)
                if value.paused==ShiftSchedule.day(Date()){Text("In pausa fino a domani. Per ripartire oggi premi Inizia turno.").font(BrandFont.subheadline)}
                Text("Autorizzazione valida fino al "+(RomeDate.parse(value.expires_at)?.formatted(date:.abbreviated,time:.omitted) ?? "—")+". Un solo telefono per account.").font(BrandFont.caption).foregroundStyle(.secondary)
                Button("Disattiva il turno automatico"){automation.clear()}.buttonStyle(SecondaryActionStyle())
            }else {
                Text("Giorni lavorativi").font(BrandFont.subheadline.bold())
                ViewThatFits(in:.horizontal){dayButtons;VStack{HStack{ForEach(1...3,id:\.self){dayButton($0)}};HStack{ForEach(4...5,id:\.self){dayButton($0)}}}}
                Toggle("Attivo la condivisione automatica sul mio telefono nei giorni scelti",isOn:$understood).font(BrandFont.subheadline)
                Button("Attiva dalle 08 alle 18"){Task{await store.enableAutomaticTurn(days:days.sorted())}}.buttonStyle(PrimaryActionStyle()).disabled(!understood || days.isEmpty || !location.alwaysAuthorized || !notifications || !store.isCloud || store.isBusy || location.sharing)
                if location.sharing{Text("Metti prima in pausa il turno manuale.").font(BrandFont.caption)}
            }
            if !location.alwaysAuthorized {
                Text("Per partire in secondo piano serve Posizione → Sempre. La raccolta resta limitata al turno; puoi fermarla in ogni momento.").font(BrandFont.subheadline)
                Button("Consenti posizione in secondo piano"){location.automaticPermission()}.buttonStyle(SecondaryActionStyle())
                Button("Apri impostazioni di Tuttofare"){if let url=URL(string:UIApplication.openSettingsURLString){UIApplication.shared.open(url)}}.buttonStyle(SecondaryActionStyle())
            }
            if !notifications {Button("Consenti l’avviso delle 08:00"){Task{await store.notifications.permission(store.workspace);notifications=store.notifications.enabled}}.buttonStyle(SecondaryActionStyle())}
            Text("Su iPhone iOS decide quando riattivare un’app chiusa. L’avvio automatico è tentato quando consentito; alle 08 ricevi anche un avviso per aprire l’app e controllare. Dopo un arresto forzato devi riaprirla. Pausa ferma la condivisione per oggi; riparte dal prossimo giorno lavorativo.").font(BrandFont.caption).foregroundStyle(.secondary)
            if let problem=automation.problem{Text(problem).font(BrandFont.caption).foregroundStyle(Brand.accent)}
        }}.task{await store.notifications.status();notifications=store.notifications.enabled}
    }
    private var dayButtons:some View{HStack{ForEach(1...5,id:\.self){dayButton($0)}}}
    private func dayButton(_ d:Int)->some View{Button{if days.contains(d){days.remove(d)}else{days.insert(d)}}label:{Text(labels[d-1]).font(BrandFont.caption.bold()).padding(.vertical,10).padding(.horizontal,9).background(days.contains(d) ? Brand.accent:Brand.background,in:RoundedRectangle(cornerRadius:12)).foregroundStyle(days.contains(d) ? Color.white:Color.primary)}.buttonStyle(.plain).accessibilityAddTraits(days.contains(d) ? .isSelected:[])}
}
#endif
