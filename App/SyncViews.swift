import SwiftUI
import TuttofareCore

struct SyncView:View {
    @EnvironmentObject private var store:WorkspaceStore
    @State private var deleting:PendingOperation?
    var body:some View {
        List {
            Section("Lavorare senza connessione") {
                if store.usesOnlineOnlyStorage {
                    Label("Accesso salvato · dati dal cloud",systemImage:"wifi")
                    Text("L’accesso rimane protetto sul Mac anche dopo la chiusura. Per consultare e modificare i dati serve Internet: attendi la conferma degli invii prima di chiudere l’app. Le vecchie copie locali rimangono conservate.").font(BrandFont.caption)
                } else {
                Toggle("Conserva le mie pratiche su questo dispositivo",isOn:Binding(get:{store.offlineEnabled},set:{store.setOfflineEnabled($0)}))
                Text("Attivandolo puoi consultare l’ultima copia, aggiungere appunti e preparare foto o PDF senza rete. La copia è cifrata, rimane su questo dispositivo e scade dopo 24 ore senza un accesso online. Gli avanzamenti del lavoro richiedono connessione.").font(BrandFont.caption).foregroundStyle(.secondary)
                if store.isOffline{Label("Stai usando la copia offline",systemImage:"wifi.slash").foregroundStyle(Brand.accent)}
                }
            }
            if !store.usesOnlineOnlyStorage {
            Section("Invii da completare · \(store.pending.count)") {
                if store.pending.isEmpty{Label("Tutto sincronizzato",systemImage:"checkmark.circle")}
                ForEach(store.pending){item in VStack(alignment:.leading,spacing:8){Text(item.title).font(BrandFont.headline);Text(item.created,format:.dateTime.day().month().hour().minute()).font(BrandFont.caption);if let problem=item.problem{Text(problem).font(BrandFont.caption).foregroundStyle(Brand.accent)}else{Text("In attesa di connessione").font(BrandFont.caption).foregroundStyle(.secondary)};HStack{Button("Riprova"){Task{await store.retryPending(item.id)}};Spacer();Button("Rimuovi dalla coda",role:.destructive){deleting=item}}}.padding(.vertical,6)}
                if !store.pending.isEmpty{Button("Sincronizza adesso"){Task{await store.refresh()}}.disabled(store.isBusy)}
            }
            }
        }.brandedList().brandedNavigation().navigationTitle("Connessione e invii").confirmationDialog("Rimuovere questo invio? Il contenuto non ancora caricato andrà perso.",isPresented:Binding(get:{deleting != nil},set:{if !$0{deleting=nil}}),titleVisibility:.visible){Button("Rimuovi dalla coda",role:.destructive){if let deleting{store.discardPending(deleting.id)};deleting=nil};Button("Annulla",role:.cancel){deleting=nil}}
    }
}
