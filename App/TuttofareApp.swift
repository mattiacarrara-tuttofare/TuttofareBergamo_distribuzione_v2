import SwiftUI
import TuttofareCore
import TuttofareCloud

@main
struct TuttofareApp: App {
    init() { BrandFont.register();WorkdayAutomation.shared.register() }
    #if PUSH_ENABLED
    #if os(iOS)
    @UIApplicationDelegateAdaptor(PushAppDelegate.self) private var pushDelegate
    #else
    @NSApplicationDelegateAdaptor(PushAppDelegate.self) private var pushDelegate
    #endif
    #endif
    @StateObject private var store = WorkspaceStore()
    @StateObject private var protection = LocalProtection()
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store).environmentObject(protection)
                .tint(Brand.accent)
                .font(BrandFont.body)
                .preferredColorScheme(.light)
                .environment(\.locale, Locale(identifier: "it_IT"))
                .environment(\.timeZone, TimeZone(identifier: "Europe/Rome")!)
                .environment(\.calendar, RomeDate.calendar)
                .onOpenURL { url in Task { await store.handleSignInLink(url) } }
        }
        #if os(macOS)
        .defaultSize(width: 1180, height: 820)
        #endif
    }
}

@MainActor final class WorkspaceStore: ObservableObject {
    // Mac keeps its existing online-only data flow, independently of the
    // persistent Keychain login. Old encrypted offline archives are untouched.
    var usesOnlineOnlyStorage: Bool {
        #if os(macOS)
        return true
        #else
        return false
        #endif
    }
    init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--demo-preparation") {preview.showPreparationExample()}
        if ProcessInfo.processInfo.arguments.contains("--demo-organization") {preview.showOrganizationExample()}
        if ProcessInfo.processInfo.arguments.contains("--demo-agenda") {preview.showAgendaExample()}
        #endif
        #if os(macOS)
        isRestoring = true
        #endif
    }
    @Published var previewPerson: Person = .mattia
    @Published private var preview = PreviewWorkspace()
    @Published var error: String?
    @Published private var cloudWorkspace: Workspace?
    @Published var showCloudLogin = false
    @Published var isBusy = false
    @Published private(set) var isRestoring = UserDefaults.standard.bool(forKey:"tuttofare.resumeCloudOnLaunch")
    @Published var showSyncSheet=false
    @Published var noticeLink:String?
    @Published private(set) var isOffline=false
    @Published private(set) var pending:[PendingOperation]=[]
    @Published private(set) var offlineEnabled=false
    @Published private(set) var savingTaskID: String?
    @Published private(set) var checklistFailures: [String:String] = [:]
    private var checklistAttempts: [String:String] = [:]
    @Published private(set) var checklistSaving = false
    @Published var checklistFeedback: String?
    let notifications=NotificationService()
    private let vault=OfflineVault()
    private var syncing=false
    private var cloud: CloudPilot?
    private var attemptedRestore=false
    private let resumePreference="tuttofare.resumeCloudOnLaunch"
    var isCloud: Bool { cloudWorkspace != nil }
    var person: Person { cloudWorkspace?.actor.person ?? previewPerson }
    var workspace: Workspace { cloudWorkspace ?? preview.snapshot(for: previewPerson) }
    var events: [AgendaEvent] { Agenda.events(in: workspace) }
    var mine: [WorkTask] { workspace.tasks.filter { $0.assignee == person.rawValue && $0.done == 0 && $0.cancelled == 0 } }
    var readyMine: [WorkTask] { ChecklistPlan.ordered(mine.filter { $0.state == "ready" }) }
    private func cloudClient() throws -> CloudPilot {
        if let cloud { return cloud }
        guard let url = Bundle.main.url(forResource: "Cloud", withExtension: "json") else { throw APIError.unconfigured }
        let client = CloudPilot(configuration: try CloudConfiguration.load(from: url)); cloud = client; return client
    }
    func requestSignInLink(email: String) async throws { try await cloudClient().requestSignInLink(email: email) }
    func handleSignInLink(_ url: URL) async {
        do {
            let snapshot = try await cloudClient().handleCallback(url)
            guard snapshot.actor.person != nil else { throw APIError.forbidden }
            try acceptSnapshot(snapshot); showCloudLogin=false; error=nil
            UserDefaults.standard.set(true,forKey:resumePreference)
        } catch { self.error="Accesso non riuscito. " + error.localizedDescription }
    }
    func resumeCloud() async throws {
        let snapshot = try await cloudClient().workspace()
        guard snapshot.actor.person != nil else { throw APIError.forbidden }
        try acceptSnapshot(snapshot); error=nil
        UserDefaults.standard.set(true,forKey:resumePreference)
    }
    func restorePreviousSession() async {
        guard !attemptedRestore else {return};attemptedRestore=true
        defer {isRestoring=false}
        #if !os(macOS)
        guard UserDefaults.standard.bool(forKey:resumePreference) else {return}
        #endif
        isBusy=true;defer{isBusy=false}
        do {try await resumeCloud()}
        catch APIError.forbidden { await invalidateAccess() }
        catch APIError.signInRequired { await invalidateAccess(message:"Accedi di nuovo con la tua email personale.") }
        catch {
            if !usesOnlineOnlyStorage,ConnectionPolicy.permitsCachedWorkspace(after:error),let user=UserDefaults.standard.string(forKey:"tuttofare.lastUser"),UserDefaults.standard.bool(forKey:"tuttofare.offline."+user),let archive=try? vault.load(user),let snapshot=archive.workspace,(0..<86400).contains(Date().timeIntervalSince(archive.saved)) {
                cloudWorkspace=snapshot;pending=archive.pending;offlineEnabled=true;isOffline=true
            }else{self.error=error.localizedDescription;showCloudLogin=true}
        }
    }
    private func acceptSnapshot(_ snapshot:Workspace)throws {
        guard snapshot.actor.person != nil else{throw APIError.forbidden}
        let user=snapshot.actor.userId
        let keepOffline = !usesOnlineOnlyStorage && UserDefaults.standard.bool(forKey:"tuttofare.offline."+user)
        var savedArchive:OfflineArchive?

        // Validate existing protected data before presenting a new workspace or
        // a zero pending count. A signing/keychain change must fail closed.
        if !usesOnlineOnlyStorage {
            var archive=try vault.load(user)
            archive.workspace=keepOffline ? snapshot.withoutPresence:nil
            archive.saved=Date()
            try vault.save(archive)
            savedArchive=archive
        }

        if let previous = cloudWorkspace?.actor.userId, previous != user {
            WorkdayAutomation.shared.clear();WorkLocationService.shared.stop();checklistFailures=[:];checklistAttempts=[:];checklistFeedback=nil
        }
        cloudWorkspace=snapshot;isOffline=false
        offlineEnabled=keepOffline
        pending=savedArchive?.pending ?? []
        if !usesOnlineOnlyStorage {
            UserDefaults.standard.set(user,forKey:"tuttofare.lastUser")
        }
        Task {await WorkdayAutomation.shared.bind(user:user)}
        Task {
            await notifications.update(snapshot)
            if !usesOnlineOnlyStorage && notifications.enabled {notifications.registerRemote()}
        }
    }
    func setOfflineEnabled(_ enabled:Bool) {
        guard !usesOnlineOnlyStorage else {error="Su questo Mac i dati vengono aperti dal cloud. La copia locale precedente rimane conservata.";return}
        guard let snapshot=cloudWorkspace else{return}
        do{var archive=try vault.load(snapshot.actor.userId);archive.workspace=enabled ? snapshot.withoutPresence:nil;archive.saved=Date();try vault.save(archive);UserDefaults.standard.set(enabled,forKey:"tuttofare.offline."+snapshot.actor.userId);offlineEnabled=enabled}catch{self.error=error.localizedDescription}
    }
    private func invalidateAccess(message:String="Il tuo accesso al cloud non è più autorizzato.") async {
        if !usesOnlineOnlyStorage, let user=cloudWorkspace?.actor.userId ?? UserDefaults.standard.string(forKey:"tuttofare.lastUser"),var archive=try? vault.load(user){archive.workspace=nil;try? vault.save(archive)}
        WorkdayAutomation.shared.clear();WorkLocationService.shared.stop();await notifications.clear();cloudWorkspace=nil;isOffline=false;pending=[];checklistFailures=[:];checklistAttempts=[:];checklistFeedback=nil;UserDefaults.standard.set(false,forKey:resumePreference);self.error=message;showCloudLogin=true
    }
    func refresh(quiet:Bool=false) async {
        guard isCloud,!syncing else{return}
        isBusy=true;defer{isBusy=false}
        do {try acceptSnapshot(try await cloudClient().workspace());await flushPending()}
        catch APIError.forbidden { await invalidateAccess() }
        catch APIError.signInRequired { await invalidateAccess(message:"Accedi di nuovo con la tua email personale.") }
        catch {isOffline=ConnectionPolicy.permitsCachedWorkspace(after:error);if !quiet{self.error=isOffline ? (usesOnlineOnlyStorage ? "Connessione non disponibile. L’accesso rimane salvato: riprova ad aggiornare quando torna Internet.":"Connessione non disponibile. Gli invii preparati sono conservati nella coda protetta. Riprova ad aggiornare."):"Aggiornamento non riuscito: "+error.localizedDescription}}
    }
    func setTurn(_ action:String,data:[String:String]=[:])async {
        if action=="stop" {WorkdayAutomation.shared.pause();WorkLocationService.shared.stop()}
        guard !isBusy else{return}
        isBusy=true;defer{isBusy=false}
        do {
            if action=="start" && !WorkLocationService.shared.authorized {throw APIError.validation("Consenti prima l’accesso alla posizione.")}
            let session=try await cloudClient().turn(action,data:data)
            if action=="start",let token=session.token,let until=RomeDate.parse(session.expires_at) {
                do{WorkdayAutomation.shared.resumedManually();try WorkLocationService.shared.start(token:token,expires:until)}
                catch{_ = try? await cloudClient().turn("stop");throw error}
            }
            await refresh(quiet:true)
        }catch{self.error=error.localizedDescription}
    }
    #if os(iOS)
    func enableAutomaticTurn(days:[Int])async {
        guard !isBusy,isCloud else{return};isBusy=true;defer{isBusy=false}
        do{guard WorkLocationService.shared.alwaysAuthorized else{throw APIError.validation("Consenti prima la posizione Sempre nelle impostazioni di Tuttofare.")}
            try await WorkdayAutomation.shared.install(try await cloudClient().enableAutomaticTurn(days:days))
        }catch{self.error=error.localizedDescription}
    }
    #endif
    func signOut() async {
        guard !checklistSaving else{error="Attendi la conferma della spunta prima di uscire dall’account.";return}
        guard pending.isEmpty else{error="Hai invii da completare. Apri Altro → Connessione e invii e sincronizzali prima di uscire.";return}
        let user=cloudWorkspace?.actor.userId ?? UserDefaults.standard.string(forKey:"tuttofare.lastUser")
        do {
            // Check the persisted queue too: an unreadable archive must never
            // look like an empty queue just because session restoration failed.
            if !usesOnlineOnlyStorage,let user{try vault.validateRemoval(user)}
            WorkdayAutomation.shared.clear();WorkLocationService.shared.stop()
            _ = try? await cloudClient().turn("stop")
            if !usesOnlineOnlyStorage{try await disableRemoteDevice()}
            try await cloudClient().signOut()
            if !usesOnlineOnlyStorage,let user{try vault.remove(user)}
            dailyDrafts.removeAll()
            await notifications.clear()
            cloudWorkspace=nil;pending=[];isOffline=false;checklistFailures=[:];checklistAttempts=[:];checklistFeedback=nil
            UserDefaults.standard.set(false,forKey:resumePreference)
        }
        catch {self.error="Non è stato possibile uscire dall’account. "+error.localizedDescription}
    }
    private func enqueue(_ operation:PendingOperation)async->Bool {
        if usesOnlineOnlyStorage {
            do {
                guard isCloud, !isOffline, operation.user==workspace.actor.userId else {throw APIError.validation("Per inviare serve una connessione Internet attiva.")}
                let client = try cloudClient()
                let verified = try await client.workspace()
                guard verified.actor.userId == operation.user else {throw APIError.forbidden}
                if operation.kind=="attachment",let context=operation.context,let bytes=operation.bytes {
                    try await client.uploadFile(id:operation.id,context:context,category:operation.fields["category"] ?? "reference",filename:operation.title,mime:operation.fields["mime"] ?? "",phase:operation.fields["phase"] ?? "other",data:bytes)
                } else if operation.kind=="observation" {
                    try await client.operation("tf_field",id:operation.id,changeID:operation.id,version:0,action:"observation",data:operation.fields)
                } else {throw APIError.validation("Invio non riconosciuto.")}
                await refresh(); return true
            } catch { self.error="Invio non completato. Mantieni aperta la schermata e riprova con Internet disponibile. "+error.localizedDescription;return false }
        }
        do {
            guard isCloud,operation.user==workspace.actor.userId else{throw APIError.forbidden}
            if isOffline && !offlineEnabled{throw APIError.validation("Attiva la conservazione offline prima di preparare invii senza rete.")}
            var archive=try vault.load(operation.user)
            if !archive.pending.contains(where:{$0.id==operation.id}){archive.pending.append(operation)}
            try vault.save(archive);pending=archive.pending
            if !isOffline{await flushPending()}
            return true
        }catch{self.error=error.localizedDescription;return false}
    }
    private func flushPending() async {
        guard !syncing,!isOffline,let user=cloudWorkspace?.actor.userId,!pending.isEmpty else{return}
        syncing=true;defer{syncing=false}
        do {
            // Recheck access before replaying any locally prepared content.
            try acceptSnapshot(try await cloudClient().workspace())
            for item in pending where item.problem==nil && item.user==user {
                do {
                    if item.kind=="attachment",let context=item.context,let bytes=item.bytes {
                        try await cloudClient().uploadFile(id:item.id,context:context,category:item.fields["category"] ?? "reference",filename:item.title,mime:item.fields["mime"] ?? "",phase:item.fields["phase"] ?? "other",data:bytes)
                    }else if item.kind=="observation"{try await cloudClient().operation("tf_field",id:item.id,changeID:item.id,version:0,action:"observation",data:item.fields)}
                    else{throw APIError.validation("Invio locale non riconosciuto.")}
                    var archive=try vault.load(user);archive.pending.removeAll{$0.id==item.id};try vault.save(archive);pending=archive.pending
                }catch {
                    if (error as NSError).domain==NSURLErrorDomain{isOffline=true;break}
                    var archive=try vault.load(user);if let index=archive.pending.firstIndex(where:{$0.id==item.id}){archive.pending[index].problem=error.localizedDescription};try vault.save(archive);pending=archive.pending
                }
            }
            if !isOffline{try acceptSnapshot(try await cloudClient().workspace())}
        }catch APIError.forbidden {await invalidateAccess()}
        catch APIError.signInRequired {await invalidateAccess(message:"Accedi di nuovo con la tua email personale.")}
        catch{self.error="Invii conservati sul dispositivo. Non è stato possibile completare la sincronizzazione: "+error.localizedDescription}
    }
    private var pushEnvironment:String {
        #if DEBUG
        return "sandbox"
        #else
        return "production"
        #endif
    }
    func registerRemoteDevice(_ token:String)async {
        guard isCloud else{return}
        UserDefaults.standard.set(token,forKey:"tuttofare.pushToken")
        do{try await cloudClient().registerDevice(token:token,environment:pushEnvironment,enabled:true);notifications.remoteEnabled=true;notifications.problem=nil;await notifications.update(workspace)}catch{notifications.problem="Notifiche remote non ancora attive. Gli avvisi locali restano disponibili."}
    }
    private func disableRemoteDevice()async throws {
        if let token=UserDefaults.standard.string(forKey:"tuttofare.pushToken"){try await cloudClient().registerDevice(token:token,environment:pushEnvironment,enabled:false);UserDefaults.standard.removeObject(forKey:"tuttofare.pushToken")}
    }
    func retryPending(_ id:String)async {
        do{let user=workspace.actor.userId;var archive=try vault.load(user);if let i=archive.pending.firstIndex(where:{$0.id==id}){archive.pending[i].problem=nil};try vault.save(archive);pending=archive.pending;await refresh()}catch{self.error=error.localizedDescription}
    }
    func discardPending(_ id:String){do{var archive=try vault.load(workspace.actor.userId);archive.pending.removeAll{$0.id==id};try vault.save(archive);pending=archive.pending}catch{self.error=error.localizedDescription}}
    func book(_ draft: BookingDraft) async -> String? {
        do {
            guard isCloud else { return try preview.book(draft, as: person) }
            let id = try await cloudClient().book(draft); await refresh(); return id
        } catch { self.error = error.localizedDescription; return nil }
    }
    func saveSurvey(_ id: String, changeID: String, version: Int, notes: String, trades: [String], finish: Bool = false) async -> Bool {
        do {
            if isCloud { try await cloudClient().saveSurvey(id:id,changeID:changeID,version:version,notes:notes,trades:trades,finish:finish); await refresh() }
            else { try preview.saveSurvey(practice: id, notes: notes, trades: trades, as: person) }
            return true
        }
        catch { self.error = error.localizedDescription; return false }
    }
    func reply(_ id: String, messageID: String, text: String) async -> Bool {
        do {
            if isCloud { try await cloudClient().reply(id:messageID,task:id,text:text); await refresh() }
            else { try preview.addMessage(task: id, text: text, as: person) }
            return true
        }
        catch { self.error = error.localizedDescription; return false }
    }
    func advance(practice: Practice, changeID: String, action: String, data: [String:String]) async -> Bool {
        guard isCloud else { error="Per gestire il flusso completo accedi al gestionale con la tua email."; return false }
        do {
            if action=="reschedule_survey" {try await cloudClient().rescheduleSurvey(practice:practice.id,changeID:changeID,version:practice.workflow_version ?? 0,data:data)}
            else {try await cloudClient().advance(practice:practice.id,changeID:changeID,version:practice.workflow_version ?? 0,action:action,data:data)}
            await refresh(); return true
        } catch { self.error=error.localizedDescription; return false }
    }
    func completeQuickTask(_ task: WorkTask) async {
        guard isCloud, !checklistSaving, ChecklistPlan.canCompleteNow(task, as: person), ChecklistPlan.missingRequirement(task, in:workspace) == nil else { return }
        guard !isOffline else {
            checklistFailures[task.id] = "Non salvato: serve Internet. Tocca di nuovo la spunta quando torna la rete."
            return
        }
        let user = workspace.actor.userId
        let change = checklistAttempts[task.id] ?? UUID().uuidString
        checklistAttempts[task.id] = change
        checklistSaving = true; savingTaskID = task.id; checklistFeedback = nil
        checklistFailures.removeValue(forKey: task.id)
        defer { checklistSaving = false; savingTaskID = nil }
        do {
            let client = try cloudClient()
            let fresh = try await client.workspace()
            guard workspace.actor.userId == user, fresh.actor.userId == user else { throw APIError.forbidden }
            try acceptSnapshot(fresh)
            guard let current = workspace.tasks.first(where: { $0.id == task.id && $0.practice == task.practice }),
                  let p = workspace.practices.first(where: { $0.id == task.practice }) else { throw APIError.forbidden }
            if current.done == 0 {
                guard !["closed", "rejected"].contains(p.status), ChecklistPlan.canCompleteNow(current, as: person), ChecklistPlan.missingRequirement(current, in:workspace) == nil else {
                    throw APIError.validation("Il controllo è cambiato o aspetta un collega. Controlla l’indicazione aggiornata.")
                }
                try await client.advance(practice: p.id, changeID: change, version: p.workflow_version ?? 0,
                    action: "complete_task", data: ["task": current.id, "result": "", "not_needed": "false"])
                let confirmed = try await client.workspace()
                guard workspace.actor.userId == user, confirmed.actor.userId == user else { throw APIError.forbidden }
                try acceptSnapshot(confirmed)
                guard confirmed.tasks.contains(where: { $0.id == task.id && $0.done == 1 }) else {
                    throw APIError.validation("Verifica del salvataggio non riuscita. Riprova: il controllo non verrà duplicato.")
                }
            }
            checklistAttempts.removeValue(forKey: task.id)
            checklistFeedback = "Salvato · " + task.shortTitle
        } catch {
            guard workspace.actor.userId == user else { return }
            checklistFailures[task.id] = "Salvataggio non confermato. Tocca di nuovo la spunta per verificare e riprovare. " + error.localizedDescription
            self.error = checklistFailures[task.id]
        }
    }
    func uploadFile(_ file:SelectedFile,context:AttachmentContext,category:String,phase:String) async -> Bool {
        guard isCloud else{error="Entra nel cloud per aggiungere file.";return false}
        return await enqueue(PendingOperation(id:file.id,user:workspace.actor.userId,title:file.name,kind:"attachment",fields:["category":category,"phase":phase,"mime":file.mime],context:context,bytes:file.data,created:Date()))
    }
    func addObservation(id:String,practice:String,text:String) async -> Bool {
        guard isCloud else{error="Entra nel cloud per aggiungere appunti.";return false}
        return await enqueue(PendingOperation(id:id,user:workspace.actor.userId,title:"Appunto sul lavoro",kind:"observation",fields:["practice":practice,"notes":text,"captured_at":RomeDate.string(Date())],created:Date()))
    }
    func downloadFile(_ id:String) async throws -> (Data,String,String) {try await cloudClient().downloadFile(id:id)}
    func perform(_ endpoint:String,id:String,changeID:String,version:Int=0,action:String,data:[String:String]) async -> Bool {
        guard isCloud else {error="Entra nel cloud per salvare questa operazione.";return false}
        do {try await cloudClient().operation(endpoint,id:id,changeID:changeID,version:version,action:action,data:data);await refresh();return true}
        catch {self.error=error.localizedDescription;return false}
    }
    func saveParties(_ p:Practice,change:String,billing:PartyDetails,owner:PartyDetails,matches:Bool?,verify:Bool) async -> Bool {
        guard isCloud else {error="Entra nel cloud per salvare.";return false}
        do {try await cloudClient().saveParties(id:p.id,change:change,version:p.workflow_version ?? 0,billing:billing,owner:owner,matches:matches,verify:verify);await refresh();return true}
        catch {self.error=error.localizedDescription;return false}
    }
    func saveCustomer(_ c:Customer,change:String,first:String,last:String,address:String,phone:String,email:String,notes:String,billing:PartyDetails) async -> Bool {
        guard isCloud else {error="Entra nel cloud per salvare.";return false}
        do {try await cloudClient().saveCustomer(c,change:change,first:first,last:last,address:address,phone:phone,email:email,notes:notes,billing:billing);await refresh();return true}
        catch {self.error=error.localizedDescription;return false}
    }
    func savePreferences(_ value:CalendarPreferences) async -> Bool {
        do {try await cloudClient().preferences(value);await refresh();return true}catch{self.error=error.localizedDescription;return false}
    }
    func signReport(id:String,report:String,signer:String,strokes:[[InkPoint]],waiver:String,consent:Bool) async -> Bool {
        do {try await cloudClient().signReport(id:id,report:report,signer:signer,strokes:strokes,waiver:waiver,consent:consent);await refresh();return true}catch{self.error=error.localizedDescription;return false}
    }
    var dailyDrafts:[String:DailyReportDraft]=[:]
    func dailyAgenda(day:String,person:String?) async throws -> [DailyReportEntry] {
        if !isCloud {return DailyReportEntry.preview(events:events,day:day,person:person,actor:self.person.rawValue)}
        return try await cloudClient().dailyAgenda(day:day,person:person)
    }
    func dailyHistory(practice:String) async throws -> [DailyReportEntry] {
        guard isCloud else{return []};return try await cloudClient().dailyHistory(practice:practice)
    }
    func saveDaily(id:String,change:String,version:Int,data:[String:String]) async throws -> DailyReportEntry {
        guard isCloud else {throw APIError.validation("Entra nel cloud per salvare il rapportino.")}
        return try await cloudClient().saveDaily(id:id,change:change,version:version,data:data)
    }
    func dailyDraft(_ entry:DailyReportEntry)->DailyReportDraft {
        let key=workspace.actor.userId+":"+entry.id
        if let draft=dailyDrafts[key] {return draft}
        let draft=DailyReportDraft(entry:entry,store:self,user:workspace.actor.userId);dailyDrafts[key]=draft;return draft
    }
    func devices()async throws->[ConnectedDevice] {try await cloudClient().devices()}
    func revokeDevice(_ id:String)async throws {try await cloudClient().revokeDevice(id)}
    func protectionStatus()async throws->ProtectionStatus {try await cloudClient().protectionStatus()}
    func backupStatus()async throws->CloudBackupStatus {try await cloudClient().backupStatus()}
    func backup()async throws->BackupPayload {try await cloudClient().backup()}
    func signatureCopy(_ id:String) async throws -> SignatureCopy {try await cloudClient().signatureCopy(id)}
    func readAlert(_ id:Int) async {do{try await cloudClient().readAlert(id);await refresh()}catch{self.error=error.localizedDescription}}
}

enum Brand {
    static let red = Color(hex: "BE0203")
    static let accent = red
    static let ink = Color(hex: "191919")
    static let background = Color(hex: "F6F5F3")
    static let surface = Color.white
    static let line = Color(hex: "E5E1DC")
    static let muted = Color(hex: "EEEAE5")
    static let tint = Color(hex: "F9E9E8")
}

extension Color {
    init(hex: String) {
        let value = UInt64(hex, radix: 16) ?? 0
        self.init(.sRGB, red: Double((value >> 16) & 255) / 255, green: Double((value >> 8) & 255) / 255, blue: Double(value & 255) / 255, opacity: 1)
    }
}

struct Panel<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View { content.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(Brand.surface, in: RoundedRectangle(cornerRadius:BrandRadius.card,style:.continuous)).overlay(RoundedRectangle(cornerRadius:BrandRadius.card,style:.continuous).stroke(Brand.line,lineWidth:0.7)) }
}

struct StatusPill: View {
    let text: String
    var body: some View {
        Text(text).font(BrandFont.caption.weight(.semibold)).padding(.horizontal, 10).padding(.vertical, 6)
            .foregroundStyle(Brand.accent).background(Brand.tint, in: RoundedRectangle(cornerRadius:BrandRadius.badge))
    }
}

enum Destination: Hashable { case daily, presence, officeCalendar, technicalCalendar, todos, protection, devices, search, practice(String), task(String), alerts, sync, notifications, backup, customers, equipment, reminders, documents, progress, tasks, agenda, practices }
enum SectionTab: String, CaseIterable, Identifiable {
    case home = "Home", practices = "Clienti", agenda = "Calendario", tasks = "Incarichi", more = "Altro"
    var id: String { rawValue }
    var symbol: String {
        switch self { case .home: "house"; case .agenda: "calendar"; case .practices: "folder"; case .tasks: "checklist"; case .more: "square.grid.2x2" }
    }
}

struct RootView: View {
    @EnvironmentObject private var store: WorkspaceStore
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var protection:LocalProtection
    @State private var tab: SectionTab = .home
    @State private var agendaScope="Clienti"
    @State private var showSearch=false
    var body: some View {
        VStack(spacing:0) {
          connectionBar
          Group {
            #if os(macOS)
            NavigationSplitView {
                VStack(alignment: .leading, spacing: 18) {
                    BrandLogoView(height:48).padding(.top, 12)
                    Eyebrow(title:"Area di lavoro").padding(.horizontal,12)
                    VStack(spacing:6) {
                        ForEach(SectionTab.allCases) { item in
                            Button { tab=item } label: {
                                HStack(spacing:12) {
                                    Image(systemName:item.symbol).font(.system(size:18)).frame(width:22)
                                    Text(item.rawValue).font(.system(size:14,weight:.semibold))
                                    Spacer()
                                }.padding(.horizontal,12).frame(height:42)
                                    .foregroundStyle(tab == item ? Brand.accent : Color.secondary)
                                    .background(tab == item ? Brand.red.opacity(0.07) : .clear,in:RoundedRectangle(cornerRadius:10))
                            }.buttonStyle(.plain).accessibilityAddTraits(tab == item ? .isSelected : [])
                        }
                    }
                    Spacer()
                    HStack(spacing:10) {
                        Avatar(name:Person.label(store.person.rawValue))
                        VStack(alignment:.leading,spacing:3) { Text(Person.label(store.person.rawValue)).font(BrandFont.subheadline.weight(.semibold)); Text(store.isCloud ? "Accesso personale" : "Dimostrazione").font(BrandFont.caption2).foregroundStyle(.secondary) }
                        Spacer()
                    }.padding(.bottom,16)
                }.padding(.horizontal,14).background(Brand.surface).navigationSplitViewColumnWidth(min:190,ideal:210,max:250)
            } detail: { stack(tab) }
            #else
            TabView(selection: $tab) {
                ForEach(SectionTab.allCases) { item in stack(item).tabItem { Label(item.rawValue, systemImage: item.symbol) }.tag(item) }
            }
            #endif
          }
          ChecklistSaveBar().fixedSize(horizontal:false,vertical:true)
        }
        #if os(macOS)
        .frame(minWidth:780,minHeight:600)
        #endif
        .disabled(store.isRestoring).opacity(store.isRestoring ? 0 : 1).accessibilityHidden(store.isRestoring)
        .overlay {
            if store.isRestoring {
                VStack(spacing:22) {
                    Image("BrandLogo").resizable().scaledToFit().frame(width:210,height:90)
                    ProgressView("Sto aprendo la tua area di lavoro…")
                }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Brand.background)
            }
        }
        .sheet(isPresented:$showSearch){NavigationStack{SearchView().toolbar{ToolbarItem(placement:.cancellationAction){Button("Chiudi"){showSearch=false}}}}}
        .sheet(isPresented: $store.showCloudLogin) { CloudSignInView() }
        .sheet(isPresented:$store.showSyncSheet){NavigationStack{SyncView().toolbar{ToolbarItem(placement:.cancellationAction){Button("Chiudi"){store.showSyncSheet=false}}}}}
        .onReceive(NotificationCenter.default.publisher(for:.tuttofarePushToken)){n in if let token=n.object as? String{Task{await store.registerRemoteDevice(token)}}}
        .onReceive(store.notifications.$selectedLink){link in if let link{store.noticeLink=link}}
        .sheet(isPresented:Binding(get:{store.noticeLink != nil && store.isCloud},set:{if !$0{store.noticeLink=nil}})){if let link=store.noticeLink{NotificationTarget(link:link)}}
        .task {await store.restorePreviousSession()}
        .task {while !Task.isCancelled{do{try await Task.sleep(for:.seconds(60))}catch{return};if scenePhase == .active && store.isCloud && !store.isBusy{await store.refresh(quiet:true)}}}
        .onAppear{protection.phase(scenePhase)}
        .onChange(of:scenePhase) {_,phase in protection.phase(phase);if phase == .active && store.isCloud && !store.isBusy {Task {await store.refresh()}}}
        .alert("Controlla questo passaggio", isPresented: Binding(get: { store.error != nil }, set: { if !$0 { store.error = nil } })) {
            Button("Ho capito", role: .cancel) { store.error = nil }
        } message: { Text(store.error ?? "") }
    }
    private func stack(_ item: SectionTab) -> some View {
        NavigationStack {
            Group {
                switch item {
                case .home: HomeView{destination in
                    switch destination {
                    case .practices:tab = .practices
                    case .tasks:tab = .tasks
                    case .officeCalendar:agendaScope="Ufficio";tab = .agenda
                    case .technicalCalendar:agendaScope="Tecnici";tab = .agenda
                    default:agendaScope="Clienti";tab = .agenda
                    }
                }
                case .agenda: AgendaView(initialScope:agendaScope).id(agendaScope)
                case .practices: PracticesView()
                case .tasks: TasksView()
                case .more: MoreView()
                }
            }
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case .officeCalendar: AgendaView(initialScope:"Ufficio")
                case .technicalCalendar: AgendaView(initialScope:"Tecnici")
                case .daily: DailyReportView()
                case .todos: PersonalTodosView()
                case .presence: TeamPresenceView()
                case .protection: ProtectionView()
                case .devices: DevicesView()
                case .search: SearchView()
                case .practice(let id): PracticeView(id: id)
                case .task(let id): TaskView(id: id)
                case .customers: CustomersView()
                case .equipment: InventoryView()
                case .reminders: RemindersView()
                case .documents: DocumentsView()
                case .progress: NativeProgressView()
                case .alerts: AlertsView()
                case .sync: SyncView()
                case .backup: BackupView()
                case .notifications: NotificationSettingsView(service:store.notifications)
                case .tasks: TasksView()
                case .agenda: AgendaView()
                case .practices: PracticesView()
                }
            }
        }.brandedNavigation().id(item.rawValue + store.person.rawValue + (store.isCloud ? "cloud" : "preview"))
    }
    private var connectionBar: some View {
        HStack(spacing:8) {
            Image(systemName:store.isCloud ? (store.isOffline ? "wifi.slash":"cloud") : "testtube.2")
            Text(store.isCloud ? (store.isOffline ? (store.usesOnlineOnlyStorage ? "Connessione da ripristinare":"Senza rete · copia locale"):"Gestionale online · " + store.person.displayName) : "Demo · dati di esempio")
                .font(BrandFont.caption.weight(.medium))
            Spacer(minLength:4)
            Button{showSearch=true}label:{Label("Cerca",systemImage:"magnifyingglass").font(BrandFont.caption.bold()).frame(minHeight:36)}.buttonStyle(.plain)
            if store.isCloud {
                if !store.pending.isEmpty {Button("\(store.pending.count) da inviare"){store.showSyncSheet=true}.font(BrandFont.caption)}
                Button {Task{await store.refresh()}} label:{Image(systemName:"arrow.clockwise").frame(width:38,height:32)}
                    .buttonStyle(.plain).disabled(store.isBusy).accessibilityLabel("Aggiorna dal cloud")
            } else {Button("Accedi"){store.showCloudLogin=true}.font(BrandFont.caption.weight(.semibold)).frame(minHeight:32).accessibilityLabel("Accedi al cloud")}
        }.padding(.horizontal,20).foregroundStyle(.secondary).background(Brand.surface)
            .overlay(alignment:.bottom){Divider()}
    }
}
