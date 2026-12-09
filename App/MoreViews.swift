import SwiftUI
import TuttofareCore

struct MoreView: View {
    @EnvironmentObject private var store: WorkspaceStore
    var body: some View {
        #if os(macOS)
        desktopMore
        #else
        List {
            Section {
                HStack(spacing:16){BrandLogoView(height:38);Spacer();Avatar(name:Person.label(store.person.rawValue))}.padding(.vertical,6).listRowSeparator(.hidden)
                NavigationLink {CloudInformationView()} label:{Label("Dove sono salvati i dati?",systemImage:"externaldrive.badge.icloud")}
            }
            Section("Lavoro quotidiano") {
                NavigationLink(value:Destination.daily){Label("Fine giornata",systemImage:"checkmark.rectangle.stack")}
                NavigationLink(value:Destination.todos){Label("Lista personale",systemImage:"checklist")}
                NavigationLink(value:Destination.search){Label("Cerca in tutto",systemImage:"magnifyingglass")}
                NavigationLink(value: Destination.alerts) {Label("Avvisi e scadenze",systemImage:"bell")}
                NavigationLink(value: Destination.customers) { Label("Clienti e storico", systemImage: "person.text.rectangle") }
                NavigationLink(value: Destination.reminders) { Label("Promemoria e incarichi rapidi", systemImage: "bell.badge") }
                NavigationLink(value: Destination.documents) { Label("Documenti e allegati", systemImage: "paperclip") }
                NavigationLink(value: Destination.equipment) { Label("Attrezzature e mezzi", systemImage: "truck.box") }
            }
            Section("Impostazioni e dati") {NavigationLink(value:Destination.protection){Label("Protezione e servizi",systemImage:"lock.shield")}
                if store.isCloud && store.person == .mattia{NavigationLink(value:Destination.backup){Label("Backup protetto",systemImage:"externaldrive.badge.checkmark")}}
                NavigationLink(value:Destination.notifications){Label("Notifiche",systemImage:"bell.badge")}
                NavigationLink {PrivacyInformationView()} label:{Label("Dati e riservatezza",systemImage:"hand.raised")}
                NavigationLink(value: Destination.sync){Label("Connessione e invii",systemImage:store.pending.isEmpty ? "arrow.triangle.2.circlepath":"arrow.up.circle");if !store.pending.isEmpty{Text("\(store.pending.count)")}}}
            Section(store.isCloud ? "Il tuo accesso" : "Prova dell’interfaccia") {
                if store.isCloud {
                    Label(Person.label(store.person.rawValue),systemImage:"person.crop.circle.badge.checkmark")
                    Text("Accesso personale all’archivio condiviso dell’app. I permessi sono verificati dal server.").font(BrandFont.footnote).foregroundStyle(.secondary)
                    Button("Esci dal cloud") { Task { await store.signOut() } }
                } else {
                    Picker("Mostra l’esempio di", selection: $store.previewPerson) { ForEach(Person.allCases) { Text($0.displayName).tag($0) } }
                    Text("Il selettore cambia solo gli esempi in memoria, senza accedere al cloud.").font(BrandFont.footnote).foregroundStyle(.secondary)
                    Button("Accedi al cloud") { store.showCloudLogin=true }
                }
                NavigationLink(value: Destination.progress) { Label("Funzioni dell’app", systemImage: "list.clipboard") }
            }
            Section {
                Link(destination: URL(string: "https://tuttofare-bergamo-lavori.boomingbaton2.chatgpt.site")!) { Label("Apri l’archivio web separato", systemImage: "arrow.up.right.square") }
                Text("Questo collegamento web apre un archivio distinto da quello dell’app. Gli esempi della dimostrazione senza accesso si azzerano chiudendo l’app.").font(BrandFont.footnote).foregroundStyle(.secondary)
            }
        }.brandedList().brandedNavigation().navigationTitle("Altro")
        #endif
    }
    #if os(macOS)
    private var desktopMore:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:22) {
                HStack {SectionHeading(title:"Strumenti e impostazioni",subtitle:"Tutto quello che serve al lavoro del team.");Spacer();Avatar(name:Person.label(store.person.rawValue))}
                WorkspaceCards(minimum:360,spacing:20,maximumColumns:2) {
                    Panel {
                        VStack(alignment:.leading,spacing:16) {
                            Eyebrow(title:"Lavoro quotidiano")
                            desktopLink("Lista personale","checklist",.todos)
                            desktopLink("Cerca in tutto","magnifyingglass",.search)
                            desktopLink("Avvisi e scadenze","bell",.alerts)
                            desktopLink("Clienti e storico","person.text.rectangle",.customers)
                            desktopLink("Promemoria e incarichi","bell.badge",.reminders)
                            desktopLink("Documenti e allegati","paperclip",.documents)
                            desktopLink("Attrezzature e mezzi","truck.box",.equipment)
                        }
                    }
                    VStack(alignment:.leading,spacing:20) {
                        Panel {
                            VStack(alignment:.leading,spacing:16) {
                                Eyebrow(title:"Impostazioni e dati")
                                desktopLink("Protezione e servizi","lock.shield",.protection)
                                if store.isCloud && store.person == .mattia {desktopLink("Backup protetto","externaldrive.badge.checkmark",.backup)}
                                desktopLink("Notifiche","bell.badge",.notifications)
                                desktopLink("Connessione e invii","arrow.triangle.2.circlepath",.sync)
                                NavigationLink {CloudInformationView()} label:{Label("Dove sono salvati i dati?",systemImage:"externaldrive.badge.icloud").frame(maxWidth:.infinity,alignment:.leading)}.buttonStyle(.plain)
                                NavigationLink {PrivacyInformationView()} label:{Label("Dati e riservatezza",systemImage:"hand.raised").frame(maxWidth:.infinity,alignment:.leading)}.buttonStyle(.plain)
                            }
                        }
                        Panel {
                            VStack(alignment:.leading,spacing:14) {
                                Eyebrow(title:store.isCloud ? "Il tuo accesso":"Prova dell’interfaccia")
                                if store.isCloud {
                                    Text(Person.label(store.person.rawValue)).font(BrandFont.headline)
                                    Text("Accesso personale. Ogni collega vede solo le aree autorizzate.").font(BrandFont.caption).foregroundStyle(.secondary)
                                    Button("Esci dal cloud"){Task{await store.signOut()}}
                                } else {
                                    Picker("Mostra l’esempio di",selection:$store.previewPerson){ForEach(Person.allCases){Text($0.displayName).tag($0)}}
                                    Text("Solo esempi in memoria, senza accesso ai dati del cloud.").font(BrandFont.caption).foregroundStyle(.secondary)
                                    Button("Accedi al cloud"){store.showCloudLogin=true}
                                }
                                desktopLink("Funzioni dell’app","list.clipboard",.progress)
                            }
                        }
                    }
                }
                Link("Apri l’archivio web separato",destination:URL(string:"https://tuttofare-bergamo-lavori.boomingbaton2.chatgpt.site")!)
                Text("Questo collegamento web apre un archivio distinto da quello dell’app.").font(BrandFont.caption).foregroundStyle(.secondary)
            }.padding(20).frame(maxWidth:.infinity,alignment:.leading)
        }.background(Brand.background).tint(Brand.accent).navigationTitle("Altro")
    }
    private func desktopLink(_ title:String,_ symbol:String,_ destination:Destination)->some View {
        NavigationLink(value:destination){HStack(spacing:12){Image(systemName:symbol).foregroundStyle(Brand.accent).frame(width:22);Text(title).foregroundStyle(Brand.ink);Spacer();Image(systemName:"chevron.right").font(BrandFont.caption).foregroundStyle(.secondary)}.font(BrandFont.subheadline).frame(minHeight:30).contentShape(Rectangle())}.buttonStyle(.plain)
    }
    #endif
}

struct CustomersView: View {
    @EnvironmentObject private var store: WorkspaceStore
    @State private var search = ""
    @State private var selected:Customer?
    @State private var editing:Customer?
    @State private var created:String?
    var body: some View {
        List {
            ForEach(store.workspace.customers.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }) { customer in
                Section(customer.name) {
                    if store.person.canBook {HStack{Button("Nuovo appuntamento"){selected=customer};Button("Modifica anagrafica"){editing=customer}}}
                    Text(customer.address).font(BrandFont.subheadline).foregroundStyle(.secondary)
                    ForEach(store.workspace.practices.filter { $0.customer_id == customer.id }) { p in
                        NavigationLink(value: Destination.practice(p.id)) { VStack(alignment: .leading, spacing: 6) { Text(p.title); Text(p.stageLabel).font(BrandFont.caption).foregroundStyle(.secondary) } }
                    }
                }
            }
        }.brandedList().brandedNavigation().navigationTitle("Clienti e storico").searchable(text: $search, prompt: "Cerca cliente").sheet(item:$selected){customer in BookingView(customer:customer){created=$0}}.sheet(item:$editing){CustomerEditor(customer:$0)}.navigationDestination(isPresented:Binding(get:{created != nil},set:{if !$0{created=nil}})){if let created{PracticeView(id:created)}}
    }
}

struct DocumentsView: View {
    @EnvironmentObject private var store: WorkspaceStore
    @State private var reminder:Reminder?
    var body: some View {
        List {
            if store.workspace.documents.isEmpty {
                ContentUnavailableView("Nessun documento", systemImage: "doc.on.doc", description: Text("Apri una pratica e premi + in Foto e documenti per aggiungere il preventivo o l’offerta di un fornitore."))
            }
            ForEach(store.workspace.documents) { file in
                if let practice=file.practice {NavigationLink(value:Destination.practice(practice)){VStack(alignment: .leading, spacing: 7) { Label(file.filename, systemImage: "doc"); Text(Person.label(file.author) + " · " + (store.workspace.practices.first{$0.id==practice}?.client ?? "Pratica collegata")).font(BrandFont.caption).foregroundStyle(.secondary) }}}
                else {VStack(alignment:.leading,spacing:8){FileRow(id:file.id,name:file.filename);if let id=file.reminder,let item=store.workspace.reminders.first(where:{$0.id==id}){Button("Apri incarico: "+item.title){reminder=item}.font(BrandFont.caption)}}}
            }
        }.brandedList().brandedNavigation().navigationTitle("Documenti").sheet(item:$reminder){ReminderDetail(id:$0.id)}
    }
}

struct NativeProgressView: View {
    var body: some View {
        List {
            Section {
                Text("Dopo l’accesso, le funzioni operative usano l’archivio condiviso dell’app e i permessi del tuo account. Senza accesso puoi esplorare gli esempi della dimostrazione.").font(BrandFont.subheadline)
                Label("Accesso personale su iPhone, iPad e Mac",systemImage:"person.crop.circle.badge.checkmark").font(BrandFont.subheadline)
                Label("Promemoria locali sul dispositivo",systemImage:"bell").font(BrandFont.subheadline)
                Text("Attiva i promemoria in Altro → Notifiche. Gli avvisi già sincronizzati possono comparire con l’app chiusa. Le notifiche remote dal cloud non sono abilitate in questa versione: apri l’app per ricevere nuovi incarichi e aggiornamenti.").font(BrandFont.caption).foregroundStyle(.secondary)
            }
            ForEach(FeatureCatalog.all) { feature in
                VStack(alignment: .leading, spacing: 8) {
                    Label(feature.title, systemImage: feature.symbol).font(BrandFont.headline)
                    Text(feature.acceptance).font(BrandFont.subheadline).foregroundStyle(.secondary)
                }.padding(.vertical, 6)
            }
        }.brandedList().brandedNavigation().navigationTitle("Funzioni dell’app")
    }
}

struct CloudInformationView:View {
    @EnvironmentObject private var store:WorkspaceStore
    var body:some View {
        List {
            Section("Archivio condiviso") {
                Label("Archivio dell’app Tuttofare",systemImage:"externaldrive.badge.icloud").font(BrandFont.headline)
                Text("iPhone, iPad e Mac si collegano allo stesso archivio condiviso. Dopo l’accesso, le modifiche salvate riguardano i dati reali dell’azienda.")
                Text("Pratiche, appuntamenti, controlli, messaggi, foto e PDF vengono associati al tuo account e alle aree di lavoro autorizzate.").font(BrandFont.subheadline).foregroundStyle(.secondary)
            }
            Section("Chi può vedere cosa") {
                Text("Mattia: tutte le pratiche e i calendari.")
                Text("Fabi: pratiche clienti e calendario Ufficio.")
                Text("Ale: pratiche assegnate e calendario Tecnici.")
                Text("L’accesso usa la propria email. I permessi sono verificati dal cloud, anche per gli allegati.").font(BrandFont.caption).foregroundStyle(.secondary)
            }
            Section("Sul telefono e sul Mac") {
                #if os(macOS)
                Text("Su questo Mac i dati vengono letti dal cloud e l’accesso è conservato nel Portachiavi. Per salvare i controlli serve una connessione disponibile.")
                #else
                Text("La copia offline è facoltativa e cifrata. Al riavvio senza connessione puoi usare una copia sincronizzata da meno di 24 ore. I controlli vanno salvati con una connessione disponibile.")
                #endif
                NavigationLink {SyncView()} label:{Label("Connessione e invii",systemImage:"arrow.triangle.2.circlepath")}
            }
            Section("Copie di sicurezza") {
                Text("La copia automatica cifrata è conservata in un archivio privato separato. In Backup trovi la data dell’ultima copia effettivamente riuscita.").font(BrandFont.subheadline).foregroundStyle(.secondary)
                if store.person == .mattia && store.isCloud {NavigationLink {BackupView()} label:{Label("Backup protetto",systemImage:"externaldrive.badge.checkmark")}}
            }
        }.brandedList().brandedNavigation().navigationTitle("I tuoi dati")
    }
}

/// Factual product information. The published privacy policy is configured separately.
struct PrivacyInformationView: View {
    private var publishedPolicyURL: URL? {
        guard let value=Bundle.main.object(forInfoDictionaryKey:"TuttofarePrivacyPolicyURL") as? String,
              let url=URL(string:value),url.scheme=="https",url.host != nil,
              url.user==nil,url.password==nil else{return nil}
        return url
    }
    var body: some View {
        List {
            Section("Accesso e dati di lavoro") {
                Text("L’app usa la tua email per l’accesso personale. Dopo l’accesso, il servizio cloud rende disponibili i dati consentiti al tuo account.")
                Text("I dati di lavoro possono comprendere anagrafiche e recapiti dei clienti, pratiche, appuntamenti, incarichi, messaggi, foto, documenti e rapporti. Le informazioni inserite vengono salvate nell’archivio condiviso dell’app.")
            }
            Section("Sul tuo dispositivo") {
                Text("L’accesso salvato è protetto nel Portachiavi del dispositivo. Puoi scollegare l’account dalla sezione Altro.")
                #if os(iOS)
                Text("Se attivi la copia offline, l’app conserva una copia cifrata dei dati sincronizzati e gli invii in attesa. La sezione Connessione e invii mostra gli elementi da sincronizzare.")
                #else
                Text("Su questo Mac l’archivio viene aperto dal cloud. I file che scegli di esportare o salvare restano nella destinazione selezionata.")
                #endif
                Text("Nella dimostrazione senza accesso vengono usati soltanto esempi in memoria, separati dall’archivio aziendale.")
            }
            #if os(iOS)
            Section("Foto e posizione") {
                Text("Puoi scegliere le foto da allegare oppure autorizzare la fotocamera per scattarne una. L’app carica nell’archivio gli allegati che confermi di salvare.")
                Text("Se abiliti la condivisione della posizione durante il turno, la posizione viene inviata per coordinare gli interventi. Puoi interrompere la condivisione nell’app e modificare i permessi nelle impostazioni del dispositivo.")
            }
            #else
            Section("Foto e allegati") {
                Text("L’app carica nell’archivio le foto e i documenti che scegli e confermi di salvare. Questo Mac non raccoglie la tua posizione.")
            }
            #endif
            Section("Avvisi") {
                Text("Le notifiche locali sono facoltative e si gestiscono nelle impostazioni del dispositivo. Il testo degli avvisi è generico: apri l’app per leggere i dettagli del lavoro.")
            }
            Section("Informazioni e assistenza") {
                if let url=publishedPolicyURL {
                    Link(destination:url){Label("Leggi l’informativa privacy",systemImage:"arrow.up.right.square")}
                }
                Text("Per richieste sui dati e sull’accesso al gestionale, rivolgiti a Tuttofare Bergamo.")
                Link("Contatta l’azienda",destination:URL(string:"mailto:info@tuttofarebergamosrl.com")!)
            }
        }.brandedList().brandedNavigation().navigationTitle("Dati e riservatezza")
    }
}
