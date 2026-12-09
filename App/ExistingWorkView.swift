import SwiftUI
import TuttofareCore

struct ExistingWorkView:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    @State private var confirmed=false
    @State private var stage="start"
    @State private var change=UUID().uuidString
    var body:some View {
        OperationForm(title:"Aggiorna stato del lavoro",saveTitle:"Registra situazione reale",valid:confirmed,save:{
            await store.perform("tf_existing_work",id:practice.id,changeID:change,version:practice.workflow_version ?? 0,action:stage,data:["confirmed":"true"])
        }) {
            Section {
                Text(practice.surnameFirst).font(BrandFont.headline)
                Text("Registra la situazione reale del lavoro. Le verifiche di Ale restano aperte; Fabi può proseguire con i propri documenti.")
                Text("I controlli, i pagamenti e i documenti mancanti restano aperti. Il saldo richiede sempre l’approvazione di Mattia.").foregroundStyle(.secondary)
            }
            Section {Picker("A che punto è il lavoro?",selection:$stage){if practice.status != "working" {Text("Lavoro già in corso").tag("start")};Text("Intervento concluso · documenti da completare").tag("documents")};Toggle("Confermo che questa è la situazione reale",isOn:$confirmed)}
        }.onAppear {if practice.status=="working" {stage="documents"}}
    }
}
