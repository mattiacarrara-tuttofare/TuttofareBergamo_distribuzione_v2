import SwiftUI
import UserNotifications
import TuttofareCore

@MainActor final class NotificationService:NSObject,ObservableObject {
    @Published var selectedLink:String?
    override init(){super.init();UNUserNotificationCenter.current().delegate=self}
    @Published private(set) var enabled=false
    @Published private(set) var scheduled=0
    @Published var remoteEnabled=false
    @Published var problem:String?
    private var updating=false
    func permission(_ workspace:Workspace)async {
        do {enabled=try await UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound,.badge]);if enabled{await update(workspace);registerRemote()}}catch{problem=error.localizedDescription}
    }
    func registerRemote(){
        #if PUSH_ENABLED
        #if os(iOS)
        UIApplication.shared.registerForRemoteNotifications()
        #else
        NSApplication.shared.registerForRemoteNotifications()
        #endif
        #endif
    }
    func status()async {let s=await UNUserNotificationCenter.current().notificationSettings();enabled=[.authorized,.provisional].contains(s.authorizationStatus);scheduled=await UNUserNotificationCenter.current().pendingNotificationRequests().filter{$0.identifier.hasPrefix("tf-") && $0.identifier != "tf-test"}.count}
    func clear()async {UNUserNotificationCenter.current().removeAllPendingNotificationRequests();UNUserNotificationCenter.current().removeAllDeliveredNotifications();scheduled=0;remoteEnabled=false}
    func update(_ workspace:Workspace)async {
        guard !updating else{return};updating=true;defer{updating=false}
        await status();guard enabled else{return}
        if remoteEnabled {let pending=await UNUserNotificationCenter.current().pendingNotificationRequests();UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:pending.filter{$0.identifier.hasPrefix("tf-") && $0.identifier != "tf-test"}.map(\.identifier));scheduled=0;return}
        // Leave room in iOS's 64-slot limit for seven morning shift notices and a test.
        let center=UNUserNotificationCenter.current(),items=NotificationPlan.make(workspace,limit:54)
        let desired=Set(items.map{"tf-"+$0.id}),existing=await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(withIdentifiers:existing.filter{$0.identifier.hasPrefix("tf-") && $0.identifier != "tf-test" && !desired.contains($0.identifier)}.map(\.identifier))
        for item in items {
            let content=UNMutableNotificationContent();content.title="Tuttofare Bergamo";content.body=item.kind+". Apri l’app per i dettagli.";content.sound = .default;content.userInfo=["link":item.link]
            let trigger=UNTimeIntervalNotificationTrigger(timeInterval:max(1,item.due.timeIntervalSinceNow),repeats:false)
            do{try await center.add(UNNotificationRequest(identifier:"tf-"+item.id,content:content,trigger:trigger))}catch{problem="Non tutti gli avvisi sono stati programmati. "+error.localizedDescription}
        }
        scheduled=await center.pendingNotificationRequests().filter{$0.identifier.hasPrefix("tf-") && $0.identifier != "tf-test"}.count
    }
    func test()async {
        let c=UNMutableNotificationContent();c.title="Tuttofare Bergamo";c.body="La prova degli avvisi funziona. Puoi riaprire l’app.";c.sound = .default
        do{try await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier:"tf-test",content:c,trigger:UNTimeIntervalNotificationTrigger(timeInterval:10,repeats:false)))}catch{problem=error.localizedDescription}
    }
}
struct NotificationSettingsView:View {
    @EnvironmentObject private var store:WorkspaceStore
    @ObservedObject var service:NotificationService
    var body:some View {
        List {
            Section("Avvisi su questo dispositivo") {
                Label(service.enabled ? "Notifiche consentite":"Notifiche da autorizzare",systemImage:service.enabled ? "bell.badge":"bell.slash")
                if !service.enabled{Button("Attiva gli avvisi"){Task{await service.permission(store.workspace)}}}
                else{if service.remoteEnabled{Text("Avvisi gestiti dal cloud")}else{Text("\(service.scheduled) avvisi programmati sul dispositivo")};Button("Prova un avviso tra 10 secondi"){Task{await service.test()}};Text("Dopo aver premuto, lascia l’app per vedere la notifica.").font(BrandFont.caption).foregroundStyle(.secondary)}
            }
            Section {Text("Promemoria, compiti e appuntamenti già sincronizzati possono avvisarti anche con l’app chiusa. Apri regolarmente l’app per aggiornare gli orari e annullare gli avvisi non più necessari. Le impostazioni di silenzio e Full immersion del telefono restano valide.").font(BrandFont.subheadline)}
            Section("Nuove assegnazioni dai colleghi") {Text(service.remoteEnabled ? "Dispositivo collegato agli avvisi dal cloud. Promemoria, appuntamenti e nuovi incarichi possono arrivare anche con l’app chiusa.":"L’invio Apple dal cloud è ancora da attivare e collaudare. I nuovi incarichi compaiono quando l’app si aggiorna.").font(BrandFont.subheadline)}
            if let problem=service.problem{Section{Text(problem).foregroundStyle(Brand.accent)}}
        }.brandedList().brandedNavigation().navigationTitle("Notifiche").task{await service.status()}
    }
}

extension NotificationService:UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(_ center:UNUserNotificationCenter,didReceive response:UNNotificationResponse)async {
        let link=response.notification.request.content.userInfo["link"] as? String
        await MainActor.run{self.selectedLink=link}
    }
    nonisolated func userNotificationCenter(_ center:UNUserNotificationCenter,willPresent notification:UNNotification)async->UNNotificationPresentationOptions{[.banner,.sound]}
}
struct NotificationTarget:View {
    @EnvironmentObject private var store:WorkspaceStore
    @Environment(\.dismiss) private var dismiss
    let link:String
    var body:some View {
        NavigationStack {
            Group {
                if link.hasPrefix("practice:"){PracticeView(id:String(link.dropFirst(9)))}
                else if link.hasPrefix("task:"){TaskView(id:String(link.dropFirst(5)))}
                else if link.hasPrefix("reminder:"){ReminderDetail(id:String(link.dropFirst(9)))}
                else if link.hasPrefix("calendar:"),let c=store.workspace.calendar.first(where:{$0.id==String(link.dropFirst(9))}){CalendarEntryView(item:c,date:RomeDate.parse(c.due) ?? Date(),scope:c.scope)}
                else if link.hasPrefix("todo:"){PersonalTodosView()}
                else if link=="backup"{BackupView()}
                else if link=="presence"{TeamPresenceView()}
                else{AgendaView()}
            }.toolbar{ToolbarItem(placement:.cancellationAction){Button("Chiudi"){dismiss()}}}
        }
    }
}
