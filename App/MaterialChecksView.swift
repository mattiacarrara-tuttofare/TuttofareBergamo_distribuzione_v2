import SwiftUI
import TuttofareCore

struct MaterialChecksCard:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    @State private var editing=false
    @State private var saving=false
    private var plan:MaterialPlan? {practice.material_plan}
    var body:some View {
        if practice.decision=="accepted" && ["organize","scheduled","working"].contains(practice.status) && (store.person.canBook || plan?.enabled==true) {
            Panel {VStack(alignment:.leading,spacing:14){
                Label("Materiale per le prossime giornate",systemImage:"shippingbox").font(BrandFont.headline)
                if let plan,plan.enabled {
                    Text("Avvisi a "+Person.label(plan.recipient)+" dalle 18, ogni 30 minuti. Alle 19:30 anche a Mattia se manca la conferma.").font(BrandFont.caption).foregroundStyle(.secondary)
                    ForEach(plan.dates.filter{$0>=PersonalAgenda.day(Date())},id:\.self){day in
                        VStack(alignment:.leading,spacing:10){
                            Text(materialDay(day)).font(BrandFont.headline)
                            if let answer=plan.checks[day],answer.ready {Label(materialAnswer(answer.answer)+" · "+Person.label(answer.by),systemImage:"checkmark.circle.fill").font(BrandFont.subheadline).foregroundStyle(Brand.accent)}
                            else {Text("Da confermare").font(BrandFont.caption).foregroundStyle(.secondary)}
                            if store.person == .mattia || store.person.rawValue==plan.recipient {
                                if plan.checks[day]?.ready != true {HStack{answerButton("Ordinato",day,"ordered");answerButton("Già presente",day,"available")};Button("Non serve altro materiale"){Task{await answer(day,"unneeded")}}.font(BrandFont.subheadline).disabled(saving || !store.isCloud)}
                                else {Button("C’è ancora materiale da ordinare"){Task{await answer(day,"missing")}}.font(BrandFont.caption).disabled(saving || !store.isCloud)}
                            }
                        }.padding(14).frame(maxWidth:.infinity,alignment:.leading).background(Brand.background,in:RoundedRectangle(cornerRadius:BrandRadius.card))
                    }
                } else {Text("Il lavoro dura più giorni? Imposta le giornate successive: la sera prima chiediamo al tecnico se è tutto pronto.").font(BrandFont.subheadline).foregroundStyle(.secondary)}
                if store.person.canBook {Button(plan?.enabled==true ? "Modifica giornate e avvisi":"Imposta le prossime giornate"){editing=true}.buttonStyle(SecondaryActionStyle()).disabled(!store.isCloud)}
                if saving {ProgressView("Salvataggio…")}
            }}.sheet(isPresented:$editing){MaterialPlanEditor(practice:practice)}
        }
    }
    private func answerButton(_ text:String,_ day:String,_ value:String)->some View {Button(text){Task{await answer(day,value)}}.buttonStyle(SecondaryActionStyle()).disabled(saving || !store.isCloud)}
    private func answer(_ day:String,_ value:String)async{guard !saving else{return};saving=true;defer{saving=false};_ = await store.perform("tf_material_check",id:practice.id,changeID:UUID().uuidString,version:practice.workflow_version ?? 0,action:"answer",data:["date":day,"answer":value])}
}
struct MaterialPlanEditor:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    @State private var enabled=true
    @State private var recipient="Ale"
    @State private var dates:[String]=[]
    @State private var date=RomeDate.calendar.date(byAdding:.day,value:1,to:Date()) ?? Date()
    @State private var change=UUID().uuidString
    var body:some View {
        OperationForm(title:"Materiale per domani",valid:!enabled || !dates.isEmpty,save:{await store.perform("tf_material_check",id:practice.id,changeID:change,version:practice.workflow_version ?? 0,action:"configure",data:["enabled":enabled ? "true":"false","recipient":recipient,"dates":dates.sorted().joined(separator:",")])}){
            Section {Text(practice.surnameFirst).font(BrandFont.headline);Toggle("Avvisa la sera prima",isOn:$enabled)}
            if enabled {
                Section("Chi deve confermare?"){Picker("Tecnico",selection:$recipient){Text("Ale").tag("Ale");Text("Mattia").tag("Mattia")}}
                Section("Giornate in cui il lavoro prosegue"){
                    ConfirmedDatePicker("Aggiungi giornata",selection:$date,dateOnly:true)
                    Button("Aggiungi questa giornata"){let day=PersonalAgenda.day(date);if !dates.contains(day){dates.append(day)}}.disabled(dates.count>=60)
                    ForEach(dates.sorted(),id:\.self){day in HStack{Text(materialDay(day));Spacer();Button{dates.removeAll{$0==day}}label:{Image(systemName:"minus.circle")}.accessibilityLabel("Rimuovi "+materialDay(day))}}
                    Text("Queste date servono agli avvisi materiali. Gli orari degli appuntamenti si fissano nel Calendario.").font(BrandFont.caption).foregroundStyle(.secondary)
                }
                Section("Come funziona"){Text("La sera prima: 18:00, 18:30, 19:00, 19:30. Una conferma ferma gli avvisi di quella giornata. Alle 19:30, se manca, avvisiamo anche Mattia.");Text("Le notifiche a telefono chiuso richiedono il servizio e i permessi attivi. Gli avvisi interni sono disponibili nell’app.").font(BrandFont.caption).foregroundStyle(.secondary)}
            }
        }.onAppear{enabled=practice.material_plan?.enabled ?? true;dates=practice.material_plan?.dates.filter{$0>=PersonalAgenda.day(Date())} ?? [];recipient=practice.material_plan?.recipient.isEmpty==false ? practice.material_plan!.recipient:practice.assigned_to.isEmpty ? "Ale":practice.assigned_to}
    }
}
private func materialDay(_ day:String)->String {RomeDate.parse(day+"T12:00:00+01:00")?.formatted(.dateTime.weekday(.wide).day().month(.abbreviated).locale(Locale(identifier:"it_IT"))) ?? day}
private func materialAnswer(_ answer:String)->String {["ordered":"Ordinato","available":"Già presente","unneeded":"Non serve altro materiale"][answer] ?? "Da ordinare"}
