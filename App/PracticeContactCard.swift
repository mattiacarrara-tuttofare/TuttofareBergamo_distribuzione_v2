import SwiftUI
import TuttofareCore

struct PracticeContactCard:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    @State private var editing=false
    var body:some View {
        Panel {VStack(alignment:.leading,spacing:12){
            HStack {Text("Cliente e indicazioni").font(BrandFont.headline);Spacer();if store.person.canBook && practice.directoryGroup != "Archivio" {Button("Modifica"){editing=true}.font(BrandFont.subheadline.bold()).disabled(!store.isCloud)}}
            Label(practice.address,systemImage:"mappin.and.ellipse").font(BrandFont.subheadline)
            phone(practice.phone,label:"Cliente")
            if !(practice.contact_name ?? "").isEmpty || !(practice.contact_phone ?? "").isEmpty {
                Text("Contatto sul posto").font(BrandFont.caption.bold()).foregroundStyle(.secondary)
                if let name=practice.contact_name,!name.isEmpty {Text(name).font(BrandFont.subheadline.bold())}
                phone(practice.contact_phone ?? "",label:"Chiama all’arrivo")
            }
            VStack(alignment:.leading,spacing:6){Label("Note per chi va dal cliente",systemImage:"note.text").font(BrandFont.caption.bold());Text(practice.booking_notes.isEmpty ? "Nessuna indicazione aggiunta.":practice.booking_notes).font(BrandFont.subheadline).foregroundStyle(practice.booking_notes.isEmpty ? .secondary:Brand.ink)}
        }}.sheet(isPresented:$editing){PracticeDetailsEditor(practice:practice)}
    }
    @ViewBuilder private func phone(_ number:String,label:String)->some View {
        if !number.isEmpty,let url=URL(string:"tel:"+number.filter{"+0123456789".contains($0)}) {Link(destination:url){Label(label+": "+number,systemImage:"phone").font(BrandFont.subheadline)}}
    }
}
struct QuoteFollowupCard:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    @State private var confirming=false
    @State private var response=false
    @State private var intent:WorkflowIntent?
    var body:some View {
        Panel {VStack(alignment:.leading,spacing:12){
            Text("In attesa della risposta").font(BrandFont.headline)
            if let d=ClientAgenda.followupDate(practice){Label(d<=Date() ? "Da sollecitare":"Prossimo sollecito",systemImage:"bell").font(BrandFont.subheadline.bold());Text(d,format:.dateTime.day().month().hour().minute()).font(BrandFont.subheadline)}
            if let d=RomeDate.parse(practice.last_followup_at){Text("Ultimo sollecito: "+Person.label(practice.last_followup_by ?? "")+" · "+d.formatted(.dateTime.day().month().hour().minute())).font(BrandFont.caption).foregroundStyle(.secondary)}
            if store.person.canBook {Button("Ho sollecitato · ricorda tra 2 giorni"){confirming=true}.buttonStyle(SecondaryActionStyle()).disabled(!store.isCloud || store.isBusy);Button("Registra risposta del cliente"){response=true}.buttonStyle(PrimaryActionStyle()).disabled(!store.isCloud)}
            Text("Il promemoria resta attivo finché il cliente risponde. Nessun messaggio viene inviato automaticamente.").font(BrandFont.caption).foregroundStyle(.secondary)
        }}.confirmationDialog("Hai già contattato il cliente?",isPresented:$confirming,titleVisibility:.visible){Button("Sì, registra il sollecito"){if let t=store.workspace.tasks.first(where:{$0.practice==practice.id && $0.workflow_key=="followup"}){Task{_ = await store.advance(practice:practice,changeID:UUID().uuidString,action:"complete_task",data:["task":t.id,"result":"Cliente contattato; risposta ancora in attesa."])}}}}
        .confirmationDialog("Qual è la risposta del cliente?",isPresented:$response,titleVisibility:.visible){Button("Preventivo accettato"){intent = .accept};Button("Preventivo non accettato"){intent = .reject}}
        .sheet(item:$intent){WorkflowSheet(practice:practice,intent:$0)}
    }
}
