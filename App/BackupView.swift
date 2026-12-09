import SwiftUI
import UniformTypeIdentifiers
import TuttofareCore

struct BackupDocument:FileDocument {
    static var readableContentTypes:[UTType]{[.data]}
    var data:Data
    init(data:Data){self.data=data}
    init(configuration:ReadConfiguration)throws{data=configuration.file.regularFileContents ?? Data()}
    func fileWrapper(configuration:WriteConfiguration)throws->FileWrapper{FileWrapper(regularFileWithContents:data)}
}
struct BackupView:View {
    @EnvironmentObject private var store:WorkspaceStore
    @State private var cloudStatus:CloudBackupStatus?
    @State private var statusChecked=false
    @State private var statusError:String?
    @State private var password=""
    @State private var repeated=""
    @State private var status=""
    @State private var busy=false
    @State private var document:BackupDocument?
    @State private var exporting=false
    @State private var importing=false
    var body:some View {
        Form {
            Section("Copia automatica su cloud separato") {
                if let raw=cloudStatus?.completed_at,let date=RomeDate.parse(raw) {
                    Label("Ultima copia completata",systemImage:"checkmark.shield")
                    Text(date,format:.dateTime.day().month(.wide).year().hour().minute())
                    Text("Dati e \(cloudStatus?.files ?? 0) allegati inclusi.").font(BrandFont.subheadline)
                    Text("Copia notturna programmata alle 03:00, anche a Mac spento.").font(BrandFont.caption).foregroundStyle(.secondary)
                    if let error=cloudStatus?.error {Text(error).foregroundStyle(Brand.red)}
                } else if let statusError {Text(statusError).foregroundStyle(Brand.accent)} else {
                    Label(statusChecked ? "Da attivare e collaudare":"Verifica dello stato…",systemImage:"externaldrive.badge.icloud")
                    Text("Non risulta una copia automatica completata. La copia manuale qui sotto rimane disponibile.").font(BrandFont.subheadline).foregroundStyle(.secondary)
                }
            }
            Section("Copia aggiuntiva su iCloud Drive o su file") {
                Text("Al termine scegli iCloud Drive oppure una cartella nel pannello di salvataggio. Questa copia aggiuntiva comprende pratiche, calendari riservati, conversazioni, rapporti e allegati. Scegli una password e conservala separatamente: senza questa password il file non potrà essere recuperato.").font(BrandFont.subheadline)
                SecureField("Password di almeno 12 caratteri",text:$password)
                SecureField("Ripeti la password per esportare",text:$repeated)
                Button("Crea copia da salvare su iCloud o su file"){Task{await export()}}.disabled(busy || password.utf8.count<12 || password != repeated || !store.isCloud || store.isOffline)
            }
            Section("Controlla un backup esistente") {
                Text("La verifica legge il file e controlla tutti gli allegati, senza sostituire i dati aziendali. Il ripristino nel cloud va eseguito con assistenza su un ambiente separato prima di sostituire i dati in uso.").font(BrandFont.caption).foregroundStyle(.secondary)
                Button("Apri e verifica backup"){importing=true}.disabled(busy || password.count<12)
            }
            if busy{ProgressView(status)}else if !status.isEmpty{Section{Text(status)}}
        }.brandedForm().brandedNavigation().navigationTitle("Backup").task{do{cloudStatus=try await store.backupStatus()}catch{statusError="Non riesco a verificare l’ultima copia. Riprova quando la connessione è disponibile."};statusChecked=true}
            .fileExporter(isPresented:$exporting,document:document,contentType:.data,defaultFilename:"Tuttofare-"+Date().formatted(.iso8601.year().month().day())+".tuttofarebackup"){result in switch result{case .success:status="Backup salvato. Conserva la password separatamente.";case .failure:status="Il salvataggio non è stato completato."};document=nil;password="";repeated=""}
            .fileImporter(isPresented:$importing,allowedContentTypes:[.data]){result in Task{do{let url=try result.get();let scoped=url.startAccessingSecurityScopedResource();defer{if scoped{url.stopAccessingSecurityScopedResource()}};let size=try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0;guard size<=500_000_000 else{throw APIError.validation("Backup troppo grande.")};busy=true;defer{busy=false};status="Verifica in corso…";let data=try Data(contentsOf:url),secret=password;let payload=try await Task.detached{try BackupArchive.open(data,password:secret)}.value;status="Backup integro: dati e \(payload.files.count) allegati verificati. Nessun dato aziendale è stato modificato."}catch{status=error.localizedDescription}}}
    }
    private func export()async {busy=true;defer{busy=false};status="Raccolta dati e allegati…";do{let payload=try await store.backup();let secret=password;status="Protezione e controllo del backup…";let data=try await Task.detached{let data=try BackupArchive.seal(payload,password:secret);_ = try BackupArchive.open(data,password:secret);return data}.value;document=BackupDocument(data:data);exporting=true;status="Scegli dove salvare la copia."}catch{status=error.localizedDescription}}
}
