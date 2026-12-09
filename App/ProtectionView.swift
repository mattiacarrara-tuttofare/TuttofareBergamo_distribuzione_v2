import SwiftUI
import TuttofareCore

struct ProtectionView:View {
    @EnvironmentObject private var store:WorkspaceStore
    @EnvironmentObject private var protection:LocalProtection
    @State private var status:ProtectionStatus?
    @State private var failure:String?
    var body:some View {
        List {
            Section("Questo dispositivo"){
                Toggle("Proteggi l’apertura dell’app",isOn:Binding(get:{protection.enabled},set:{v in Task{await protection.configure(v)}}))
                Text("Usa Face ID, impronta o il codice del dispositivo. Quando lasci l’app, la sua anteprima viene oscurata.").font(BrandFont.caption).foregroundStyle(.secondary)
                if let problem=protection.problem{Text(problem).font(BrandFont.caption).foregroundStyle(Brand.accent)}
            }
            Section("Accesso al cloud"){
                Label(store.person.displayName+" · accesso personale",systemImage:"person.crop.circle.badge.checkmark")
                Text("I permessi vengono controllati dal cloud. Le liste personali sono separate dai calendari e dagli incarichi condivisi.").font(BrandFont.caption).foregroundStyle(.secondary)
                if store.person == .mattia{NavigationLink(value:Destination.devices){Label("Dispositivi collegati",systemImage:"laptopcomputer.and.iphone")}}
                Text("La revoca blocca le nuove richieste al cloud. Un dispositivo senza rete può conservare la copia offline già autorizzata fino a 24 ore: non è una cancellazione a distanza.").font(BrandFont.caption).foregroundStyle(.secondary)
            }
            Section("Notifiche"){
                NavigationLink{NotificationSettingsView(service:store.notifications)}label:{Label("Controlla gli avvisi",systemImage:"bell.badge")}
                Text(remoteText).font(BrandFont.subheadline)
            }
            if store.person == .mattia{Section("Copia di sicurezza"){
                if let backup=status?.backup,let date=RomeDate.parse(backup.completed_at){Label{Text(date,format:.dateTime.day().month().hour().minute())}icon:{Image(systemName:Date().timeIntervalSince(date)<36*3600 && backup.error == nil ? "checkmark.shield":"exclamationmark.shield")};Text("\(backup.files ?? 0) allegati nella copia verificata.");if Date().timeIntervalSince(date)>36*3600{Text("La copia risale a più di 36 ore fa: controlla il servizio.").foregroundStyle(Brand.accent)};if let error=backup.error{Text(error).foregroundStyle(Brand.accent)}}else{Text(status == nil ? "Verifica in corso…":"Nessuna copia completata risulta al cloud.")}
                NavigationLink(value:Destination.backup){Text("Apri backup e recupero")}
            }}
            if let failure{Section{Text(failure).foregroundStyle(Brand.accent)}}
        }.brandedList().navigationTitle("Protezione e servizi").task{await load()}.refreshable{await load()}
    }
    private var remoteText:String {
        guard let status else{return "Stato del servizio da verificare."}
        guard status.push_platforms.contains("apns") else{return "Avvisi Apple dal cloud ancora da attivare. I promemoria locali restano disponibili."}
        guard let date=RomeDate.parse(status.push_checked_at),Date().timeIntervalSince(date)<600 else{return "Il servizio non risulta aggiornato negli ultimi 10 minuti. Controlla gli avvisi nell’app."}
        return status.registered ? "Dispositivo registrato. La consegna a telefono chiuso va verificata con una prova reale.":"Il dispositivo non risulta ancora registrato agli avvisi dal cloud."
    }
    private func load()async{guard store.isCloud else{failure="Accedi al cloud per verificare i servizi.";return};do{status=try await store.protectionStatus();failure=nil}catch{failure="Non riesco a verificare i servizi. Aggiorna quando la connessione è disponibile."}}
}
struct DevicesView:View {
    @EnvironmentObject private var store:WorkspaceStore
    @State private var rows:[ConnectedDevice]=[]
    @State private var selected:ConnectedDevice?
    @State private var failure:String?
    @State private var busy=false
    var body:some View {
        List {
            Section{Text("Ogni accesso personale compare qui. Puoi revocare un accesso da un telefono perso o sostituito; per rientrare servirà un nuovo link email.").font(BrandFont.subheadline)}
            ForEach(rows){item in VStack(alignment:.leading,spacing:10){HStack{Image(systemName:item.platform=="macos" ? "desktopcomputer":"iphone");Text(item.label).font(BrandFont.headline);Spacer();if item.current{Text("Questo").font(BrandFont.caption)}};Text(Person.label(item.person)+" · "+(item.active ? "Autorizzato":"Accesso chiuso")).font(BrandFont.subheadline);if let date=RomeDate.parse(item.seen){Text("Ultimo utilizzo: "+date.formatted(.dateTime.day().month().hour().minute())).font(BrandFont.caption).foregroundStyle(.secondary)};if item.active && !item.current{Button("Revoca questo accesso",role:.destructive){selected=item}.disabled(busy)}}.padding(.vertical,8)}
            if let failure{Text(failure).foregroundStyle(Brand.accent)}
        }.brandedList().navigationTitle("Dispositivi collegati").task{await load()}.refreshable{await load()}
            .confirmationDialog("Revocare questo accesso?",isPresented:Binding(get:{selected != nil},set:{if !$0{selected=nil}}),titleVisibility:.visible){if let item=selected{Button("Revoca accesso di "+item.person,role:.destructive){Task{busy=true;defer{busy=false};do{try await store.revokeDevice(item.id);await load()}catch{failure="Revoca non riuscita. Riprova quando sei online."};selected=nil}};Button("Annulla",role:.cancel){selected=nil}}}message:{Text("Le nuove richieste al cloud saranno bloccate. Le copie offline già presenti non possono essere cancellate da qui.")}
    }
    private func load()async{do{rows=try await store.devices();failure=nil}catch{failure="Elenco non disponibile. Questa funzione è riservata a Mattia."}}
}
