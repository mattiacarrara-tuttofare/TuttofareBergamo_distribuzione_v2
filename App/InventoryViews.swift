import SwiftUI
import TuttofareCore

struct InventoryView:View {
    @EnvironmentObject private var store:WorkspaceStore
    @State private var search=""
    @State private var create=false
    @State private var editing:Equipment?
    @State private var reserving:Equipment?
    @State private var selected:Reservation?
    var body:some View {
        ScrollView{VStack(alignment:.leading,spacing:20){
            SectionHeading(title:"Attrezzature e mezzi",subtitle:"Disponibilità, prenotazioni e restituzioni nello stesso posto.")
            if store.workspace.equipment.isEmpty {EmptyPanel(title:"Inventario vuoto",detail:"Aggiungi un’attrezzatura o un mezzo per iniziare.",symbol:"truck.box")}
            ForEach(store.workspace.equipment.filter{search.isEmpty || ($0.name+" "+$0.reference).localizedCaseInsensitiveContains(search)}){item in
                Panel{VStack(alignment:.leading,spacing:12){HStack{Label(item.name,systemImage:item.kind=="vehicle" ? "truck.box":"wrench.and.screwdriver").font(BrandFont.headline);Spacer();StatusPill(text:item.status=="available" ? "Disponibile":item.status=="maintenance" ? "In manutenzione":"Dismesso")};if !item.reference.isEmpty{Text(item.reference).font(BrandFont.caption).foregroundStyle(.secondary)}
                    HStack{Button("Prenota"){reserving=item}.buttonStyle(PrimaryActionStyle()).disabled(item.status != "available" || !store.isCloud);if store.person != .ale{Button("Modifica"){editing=item}.buttonStyle(SecondaryActionStyle())}}
                    let busy=(store.workspace.equipment_busy ?? []).filter{$0.equipment==item.id}
                    if !busy.isEmpty {DisclosureGroup("Periodi occupati · \(busy.count)"){ForEach(Array(busy.enumerated()),id:\.offset){_,r in if let start=RomeDate.parse(r.starts),let end=RomeDate.parse(r.ends){Text(start.formatted(date:.abbreviated,time:.shortened)+" → "+end.formatted(date:.abbreviated,time:.shortened)+(r.status=="out" ? " · ritirato":"")).font(BrandFont.caption).frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,4)}}}}
                    ForEach(store.workspace.reservations.filter{$0.equipment==item.id && ["reserved","out"].contains($0.status)}){r in Button{selected=r}label:{HStack{VStack(alignment:.leading,spacing:4){Text(Person.label(r.assignee)).font(BrandFont.subheadline.weight(.medium));if let date=RomeDate.parse(r.starts){Text(date,format:.dateTime.day().month().hour().minute()).font(BrandFont.caption)}};Spacer();Text(r.status=="out" ? "Da restituire":"Da ritirare").font(BrandFont.caption);Image(systemName:"chevron.right")}}.buttonStyle(.plain).padding(.top,6)}
                }}
            }
            DisclosureGroup("Restituzioni e prenotazioni annullate"){ForEach(store.workspace.reservations.filter{["returned","cancelled"].contains($0.status)}){r in VStack(alignment:.leading,spacing:4){Text((store.workspace.equipment.first{$0.id==r.equipment}?.name ?? "Attrezzatura")+" · "+r.assignee).font(BrandFont.subheadline);Text(r.status=="returned" ? "Restituito":"Annullato").font(BrandFont.caption).foregroundStyle(.secondary);if !r.return_note.isEmpty{Text(r.return_note).font(BrandFont.caption)}}.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,8)}}
        }.padding(20).workspaceWidth(1000)}.frame(maxWidth:.infinity).background(Brand.background).brandedNavigation().navigationTitle("Attrezzature")
            .searchable(text:$search,prompt:"Nome o riferimento")
            .toolbar{if store.person != .ale{Button{create=true}label:{Label("Aggiungi",systemImage:"plus")}.disabled(!store.isCloud)}}
            .sheet(isPresented:$create){EquipmentEditor()}.sheet(item:$editing){EquipmentEditor(item:$0)}.sheet(item:$reserving){ReservationEditor(equipment:$0)}.sheet(item:$selected){ReservationActionView(item:$0)}
    }
}
struct EquipmentEditor:View {
    @EnvironmentObject private var store:WorkspaceStore
    var item:Equipment?=nil
    @State private var id=UUID().uuidString
    @State private var change=UUID().uuidString
    @State private var name=""
    @State private var reference=""
    @State private var kind="tool"
    @State private var status="available"
    var body:some View {OperationForm(title:item==nil ? "Nuova attrezzatura":"Modifica attrezzatura",valid:!name.clean.isEmpty,save:{await store.perform("tf_equipment",id:item?.id ?? id,changeID:change,version:item?.version ?? 0,action:"save",data:["name":name,"reference":reference,"kind":kind,"status":status])}){
        Section("Identificazione"){TextField("Nome *",text:$name);Picker("Tipo",selection:$kind){Text("Attrezzatura").tag("tool");Text("Mezzo").tag("vehicle");Text("Noleggio").tag("rental")};TextField("Riferimento, targa o matricola",text:$reference)}
        Section("Disponibilità"){Picker("Stato",selection:$status){Text("Disponibile").tag("available");Text("In manutenzione").tag("maintenance");Text("Dismesso").tag("retired")};Text("Le prenotazioni attive devono essere concluse prima di mettere fuori servizio un’attrezzatura.").font(BrandFont.caption).foregroundStyle(.secondary)}
    }.onAppear{if let item{name=item.name;reference=item.reference;kind=item.kind;status=item.status}}}
}
struct ReservationEditor:View {
    @EnvironmentObject private var store:WorkspaceStore
    let equipment:Equipment
    @State private var id=UUID().uuidString
    @State private var change=UUID().uuidString
    @State private var starts=Date()
    @State private var ends=Date().addingTimeInterval(3600*4)
    @State private var assignee="Mattia"
    @State private var practice=""
    var body:some View {OperationForm(title:"Prenota attrezzatura",valid:ends>starts,save:{await store.perform("tf_reservation",id:id,changeID:change,action:"reserve",data:["equipment":equipment.id,"assignee":assignee,"practice":practice,"starts":RomeDate.string(starts),"ends":RomeDate.string(ends)])}){
        Section{Label(equipment.name,systemImage:"wrench.and.screwdriver").font(BrandFont.headline)}
        Section("Per quale lavoro?"){Picker("Chi la usa",selection:$assignee){ForEach(Person.allCases.filter{store.person != .ale || $0 == .ale}){Text($0.displayName).tag($0.rawValue)}};PracticeSelector(selected:$practice)}
        Section("Periodo"){ConfirmedDatePicker("Ritiro previsto",selection:$starts);ConfirmedDatePicker("Restituzione prevista",selection:$ends);Text("La disponibilità viene ricontrollata al salvataggio, anche se un collega sta prenotando contemporaneamente.").font(BrandFont.caption).foregroundStyle(.secondary)}
    }.onAppear{assignee=store.person.rawValue}}
}
struct ReservationActionView:View {
    @EnvironmentObject private var store:WorkspaceStore
    let item:Reservation
    @State private var change=UUID().uuidString
    @State private var action="pickup"
    @State private var note=""
    @State private var damaged=false
    var body:some View {OperationForm(title:item.status=="out" ? "Restituzione":"Ritiro attrezzatura",saveTitle:"Conferma",valid:!damaged || !note.clean.isEmpty,save:{await store.perform("tf_reservation",id:item.id,changeID:change,version:item.version,action:action,data:["note":note,"damaged":damaged ? "true":"false"])}){
        Section{Text(store.workspace.equipment.first{$0.id==item.equipment}?.name ?? "Attrezzatura").font(BrandFont.headline);Text(Person.label(item.assignee))}
        Section{if item.status=="reserved"{Picker("Operazione",selection:$action){Text("Conferma ritirato").tag("pickup");Text("Annulla prenotazione").tag("cancel")}}else{Toggle("Serve un controllo o una riparazione",isOn:$damaged)};TextField(damaged ? "Descrivi il problema *":"Note",text:$note,axis:.vertical).lineLimit(3...6)}
    }.onAppear{action=item.status=="out" ? "return":"pickup"}}
}
