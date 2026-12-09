import SwiftUI

struct CloudSignInView: View {
    @EnvironmentObject private var store: WorkspaceStore
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var sent = false
    @State private var busy = false
    @State private var problem: String?
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    BrandLogoView(height:80).frame(maxWidth:.infinity).padding(.vertical,12)
                    Text("Entra con la tua email").font(BrandFont.title2.bold())
                    Text("Ogni persona entra con la propria email. Le autorizzazioni sono decise dal servizio cloud.").foregroundStyle(.secondary)
                }
                #if os(macOS)
                Section("Accesso salvato su questo Mac") {
                    Label("Entri una volta, poi ritrovi la tua area",systemImage:"lock.shield")
                    Text("Dopo il primo accesso puoi chiudere e riaprire l’app: l’accesso resta protetto nel Portachiavi del tuo account Mac. Usa «Esci dall’account» se vuoi scollegarlo.").font(BrandFont.footnote).foregroundStyle(.secondary)
                    Text("Un nuovo link può servire se esci dall’account o se il tuo accesso viene revocato.").font(BrandFont.caption).foregroundStyle(.secondary)
                }
                #endif
                Section("La tua email") {
                    TextField("Email",text:$email).textContentType(.emailAddress).disabled(sent || busy)
                        #if os(iOS)
                        .textInputAutocapitalization(.never).keyboardType(.emailAddress)
                        #endif
                    if !sent {
                        Button("Ricevi il link per entrare") { Task { await send() } }.buttonStyle(PrimaryActionStyle()).disabled(busy || !email.contains("@"))
                    }
                }
                if sent {
                    Section("Controlla la tua posta") {
                        Label("Apri l’email su questo stesso dispositivo e premi il collegamento per entrare. Si riaprirà questa app.",systemImage:"envelope.badge").font(BrandFont.subheadline)
                        Text("Il link è personale: non inoltrarlo e non incollarlo in chat.").font(BrandFont.footnote).foregroundStyle(.secondary)
                        Button("Cambia email") { sent=false; problem=nil }.disabled(busy)
                    }
                }
                if busy { ProgressView("Attendi un momento…") }
                if let problem { Section { Label(problem,systemImage:"exclamationmark.circle").foregroundStyle(Brand.accent) } }
                if let error=store.error { Section { Text(error).foregroundStyle(Brand.accent) } }
                Section { Button("Riprova con l’accesso salvato") { Task { await resume() } }.disabled(busy) }
                Section("Il tuo archivio di lavoro") {
                    Text("Dopo l’accesso trovi le pratiche, l’agenda, gli incarichi, le foto e i documenti del tuo account. iPhone, iPad e Mac si collegano allo stesso archivio dell’app.")
                    Text("Le modifiche salvate dopo l’accesso riguardano i dati reali dell’azienda. La dimostrazione senza accesso usa soltanto esempi in memoria.").font(BrandFont.footnote).foregroundStyle(.secondary)
                    NavigationLink { PrivacyInformationView() } label: { Label("Dati e riservatezza",systemImage:"hand.raised") }
                }
            }.brandedForm().brandedNavigation().navigationTitle("Accesso personale")
                .toolbar { ToolbarItem(placement:.cancellationAction) { Button("Chiudi") { dismiss() }.disabled(busy) } }
        }
        #if os(macOS)
        .frame(minWidth:560,minHeight:650)
        #endif
    }
    private func send() async {
        busy=true; problem=nil; defer { busy=false }
        do { try await store.requestSignInLink(email:email); sent=true }
        catch { problem="Email non inviata. Controlla l’indirizzo e la connessione. " + error.localizedDescription }
    }
    private func resume() async {
        busy=true; problem=nil; defer { busy=false }
        do { try await store.resumeCloud(); dismiss() }
        catch { problem=error.localizedDescription }
    }
}
