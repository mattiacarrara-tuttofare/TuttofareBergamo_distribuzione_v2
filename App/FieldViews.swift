import SwiftUI
import TuttofareCore

private struct FieldAction:Identifiable{let id:String;let entity:String;let version:Int}
struct FieldPanel:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    @State private var section="Appunti"
    @State private var add=false
    @State private var action:FieldAction?
    private var open:Bool{!["closed","rejected"].contains(practice.status)}
    var body:some View {
        Panel{VStack(alignment:.leading,spacing:16){
            SectionHeading(title:"Sul lavoro",subtitle:"Appunti, attività svolte e lavori aggiuntivi.")
            Picker("Sezione",selection:$section){Text("Appunti").tag("Appunti");Text("Extra").tag("Extra")}.pickerStyle(.segmented)
            if open {Button{add=true}label:{Label(section=="Appunti" ? "Aggiungi appunto":section=="Extra" ? "Proponi un extra":"Registra ore o materiali",systemImage:"plus")}.buttonStyle(SecondaryActionStyle())}
            if section=="Appunti"{notes}else{extras}
            if !store.workspace.logs.filter({$0.practice==practice.id}).isEmpty {DisclosureGroup("Registrazioni precedenti"){logs}}
        }}.sheet(isPresented:$add){if section=="Appunti"{ObservationEditor(practice:practice)}else if section=="Extra"{FieldNoteEditor(practice:practice,action:"extra",entity:UUID().uuidString,version:0)}else{WorkLogEditor(practice:practice)}}
            .sheet(item:$action){FieldNoteEditor(practice:practice,action:$0.id,entity:$0.entity,version:$0.version)}
    }
    private var notes:some View {
        let items=store.workspace.observations.filter{$0.practice==practice.id}
        return VStack(alignment:.leading,spacing:12){if items.isEmpty{Text("Nessun appunto aggiuntivo.").font(BrandFont.caption).foregroundStyle(.secondary)};ForEach(items){note in VStack(alignment:.leading,spacing:7){Text(note.text).font(BrandFont.subheadline);HStack{Text(Person.label(note.author));if let date=RomeDate.parse(note.captured_at){Text(date,format:.dateTime.day().month().hour().minute())}}.font(BrandFont.caption).foregroundStyle(.secondary);ObservationPhotoButton(practice:practice,observation:note.id,editable:open)}.padding(.vertical,6)}}
    }
    private var logs:some View {
        let items=store.workspace.logs.filter{$0.practice==practice.id}
        let total=items.filter{$0.kind=="time" && $0.voided==0}.reduce(0){$0+$1.minutes}
        return VStack(alignment:.leading,spacing:12){Text("Totale registrato: \(total/60) ore e \(total%60) minuti").font(BrandFont.subheadline.weight(.semibold));ForEach(items){item in VStack(alignment:.leading,spacing:6){HStack{Text(item.kind=="time" ? "\(item.minutes) minuti · \(Person.label(item.person))":"\(item.item) · \(item.quantity.formatted()) \(item.unit)").font(BrandFont.subheadline.weight(.medium));Spacer();if item.voided==1{Text("Rettificato").font(BrandFont.caption)}};Text(item.work_date).font(BrandFont.caption).foregroundStyle(.secondary);if let cost=item.unit_cost_cents{Text("Costo unitario: "+Double(cost).dividedBy100.formatted(.currency(code:"EUR"))).font(BrandFont.caption)};if !item.notes.isEmpty{Text(item.notes).font(BrandFont.caption)};if item.voided==1{Text(item.void_reason ?? "").font(BrandFont.caption).foregroundStyle(.secondary)}else if item.can_edit && open{Button("Rettifica questa registrazione"){action=FieldAction(id:"void_log",entity:item.id,version:0)}.font(BrandFont.caption)}}.padding(.vertical,5)}}
    }
    private var extras:some View {
        let items=store.workspace.extras.filter{$0.practice==practice.id}
        return VStack(alignment:.leading,spacing:14){if items.isEmpty{Text("Nessun lavoro aggiuntivo proposto.").font(BrandFont.caption).foregroundStyle(.secondary)};ForEach(items){item in VStack(alignment:.leading,spacing:8){Text(item.description).font(BrandFont.subheadline.weight(.medium));HStack{Text(Person.label(item.author));Spacer();Text(["pending":"Da approvare","approved":"Approvato · da eseguire","rejected":"Non approvato","done":"Completato"][item.status] ?? item.status)}.font(BrandFont.caption).foregroundStyle(item.status=="pending" ? Brand.accent:.secondary);if !item.decision_note.isEmpty{Text(item.decision_note).font(BrandFont.caption)};ExtraPhotoButton(practice:practice,extra:item.id,editable:open);if open{if store.person == .mattia && item.status=="pending" {HStack{Button("Approva"){action=FieldAction(id:"approve",entity:item.id,version:item.version)};Button("Non approvare"){action=FieldAction(id:"reject",entity:item.id,version:item.version)}}.buttonStyle(SecondaryActionStyle())};if item.can_complete && item.status=="approved"{Button("Extra eseguito"){action=FieldAction(id:"finish_extra",entity:item.id,version:item.version)}.buttonStyle(SecondaryActionStyle())}}}.padding(.vertical,6)}}
    }
}
private extension Double{var dividedBy100:Double{self/100}}
struct WorkLogEditor:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    @State private var id=UUID().uuidString
    @State private var change=UUID().uuidString
    @State private var kind="time"
    @State private var person="Mattia"
    @State private var date=Date()
    @State private var minutes=60
    @State private var item=""
    @State private var quantity="1"
    @State private var unit="pz"
    @State private var cost=""
    @State private var notes=""
    var body:some View {OperationForm(title:"Ore e materiali",valid:kind=="time" || (!item.clean.isEmpty && (quantity.decimalValue ?? 0)>0),save:{
        let f=DateFormatter();f.calendar=RomeDate.calendar;f.timeZone=RomeDate.calendar.timeZone;f.dateFormat="yyyy-MM-dd"
        var data=["practice":practice.id,"kind":kind,"person":person,"date":f.string(from:date),"minutes":String(minutes),"item":item,"quantity":String(quantity.decimalValue ?? 0),"unit":unit,"notes":notes]
        if store.person != .ale && !cost.clean.isEmpty{guard let n=cost.decimalValue,n>=0,n<=1000000 else{store.error="Controlla il costo unitario.";return false};data["unit_cost_cents"]=String(Int((n*100).rounded()))}
        return await store.perform("tf_field",id:id,changeID:change,action:"log",data:data)
    }){
        Section{Text(practice.client).font(BrandFont.headline);Picker("Registra",selection:$kind){Text("Tempo lavorato").tag("time");Text("Materiale utilizzato").tag("material")}.pickerStyle(.segmented)}
        Section{Picker("Persona",selection:$person){ForEach(Person.allCases.filter{store.person != .ale || $0 == .ale}){Text($0.displayName).tag($0.rawValue)}};ConfirmedDatePicker("Giorno",selection:$date,dateOnly:true);if kind=="time"{Stepper("\(minutes/60) ore e \(minutes%60) minuti",value:$minutes,in:5...1440,step:5)}else{TextField("Materiale *",text:$item);TextField("Quantità",text:$quantity).numberKeyboard();TextField("Unità (pz, m, kg…)",text:$unit);if store.person != .ale{TextField("Costo unitario in euro (facoltativo)",text:$cost).numberKeyboard()}};TextField("Note",text:$notes,axis:.vertical).lineLimit(3...6)}
    }.onAppear{person=store.person.rawValue}}
}
struct FieldNoteEditor:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    let action:String
    let entity:String
    let version:Int
    @State private var change=UUID().uuidString
    @State private var note=""
    private var title:String{["extra":"Proponi un extra","approve":"Approva extra","reject":"Non approvare extra","finish_extra":"Conferma extra eseguito","void_log":"Rettifica registrazione"][action] ?? "Aggiorna"}
    var body:some View {OperationForm(title:title,valid:!["extra","reject","void_log"].contains(action) || !note.clean.isEmpty,save:{await store.perform("tf_field",id:entity,changeID:change,version:version,action:action,data:["practice":practice.id,"notes":note])}){
        Section{Text(practice.client).font(BrandFont.headline);TextField(action=="extra" ? "Descrivi il lavoro aggiuntivo *":"Motivo o nota",text:$note,axis:.vertical).lineLimit(5...12)}
        if action=="void_log"{Section{Text("La registrazione originale rimane nello storico e viene esclusa dai totali. Puoi poi inserire quella corretta.").font(BrandFont.subheadline)}}
        if action=="extra"{Section{Text("Mattia riceverà la proposta. Il lavoro non potrà essere chiuso finché l’extra non sarà valutato e, se approvato, completato.").font(BrandFont.subheadline)}}
    }}
}
struct ObservationEditor:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    @State private var id=UUID().uuidString
    @State private var note=""
    var body:some View {OperationForm(title:"Appunto sul lavoro",valid:!note.clean.isEmpty,save:{await store.addObservation(id:id,practice:practice.id,text:note)}){Section{Text(practice.client).font(BrandFont.headline);TextField("Cosa hai rilevato?",text:$note,axis:.vertical).lineLimit(6...14)};Section{Text("L’appunto rimane datato e firmato con il tuo nome. Dopo il salvataggio puoi aggiungere le foto.").font(BrandFont.caption).foregroundStyle(.secondary)}}}
}
