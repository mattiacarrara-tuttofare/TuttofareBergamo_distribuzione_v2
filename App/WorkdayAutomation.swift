import SwiftUI
import TuttofareCore
import TuttofareCloud
#if os(iOS)
import BackgroundTasks
import UserNotifications
import Security

/// Opportunistic iOS background refresh, with an explicit morning reminder.
/// No off-hours significant-location monitoring is used to keep the app alive.
@MainActor final class WorkdayAutomation:ObservableObject {
    static let shared=WorkdayAutomation()
    static let taskID="com.tuttofarebergamosrl.gestione.shift"
    @Published private(set) var grant:AutoTurnGrant?
    @Published var problem:String?
    private var running=false
    private var generation=0
    private var foregroundTimer:Timer?
    private let query:[String:Any]=[kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:"tuttofare.shift.v1",kSecAttrAccount as String:"automatic",kSecAttrSynchronizable as String:false]
    private let http=URLSession(configuration:.ephemeral)
    private init(){var value:CFTypeRef?;if SecItemCopyMatching(query.merging([kSecReturnData as String:true,kSecMatchLimit as String:kSecMatchLimitOne]){_,n in n} as CFDictionary,&value)==errSecSuccess,let data=value as? Data{grant=try? JSONDecoder().decode(AutoTurnGrant.self,from:data)}}
    func register(){
        BGTaskScheduler.shared.register(forTaskWithIdentifier:Self.taskID,using:nil){task in
            Task{@MainActor in
                let work=Task{await self.reconcile();task.setTaskCompleted(success:!Task.isCancelled)}
                task.expirationHandler={work.cancel()}
            }
        }
    }
    private func save(_ value:AutoTurnGrant)throws {
        let data=try JSONEncoder().encode(value)
        let updated=SecItemUpdate(query as CFDictionary,[kSecValueData as String:data] as CFDictionary)
        if updated==errSecItemNotFound {let add=query.merging([kSecValueData as String:data,kSecAttrAccessible as String:kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly]){_,n in n};guard SecItemAdd(add as CFDictionary,nil)==errSecSuccess else{throw APIError.validation("Sblocca l’iPhone per proteggere la programmazione.")}}
        else if updated != errSecSuccess {throw APIError.validation("Non riesco a salvare la programmazione protetta.")}
        grant=value
    }
    func install(_ value:AutoTurnGrant)async throws {generation+=1;try save(value);problem=nil;await reminders();await reconcile()}
    func bind(user:String)async {if let grant,grant.user_id != user{clear()};await reconcile()}
    func clear(){
        let old=grant;generation+=1;grant=nil;SecItemDelete(query as CFDictionary);foregroundTimer?.invalidate();foregroundTimer=nil
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier:Self.taskID);UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers:(1...7).map{"shift-morning-\($0)"});WorkLocationService.shared.stop()
        if let old{Task{_ = try? await rpc(old,"disable")}}
    }
    func pause(){
        generation+=1;WorkLocationService.shared.stop()
        if var value=grant{value.paused=ShiftSchedule.day(Date());do{try save(value)}catch{clear();return};Task{_ = try? await rpc(value,"pause")}}
        schedule()
    }
    func resumedManually(){if var value=grant{value.paused=nil;try? save(value)};schedule()}
    func reconcile()async {
        guard !running,let value=grant else{return};running=true;defer{running=false;schedule()}
        if (RomeDate.parse(value.expires_at) ?? .distantPast)<=Date(){if WorkLocationService.shared.automatic{WorkLocationService.shared.stop()};problem="Autorizzazione scaduta. Disattiva e riattiva il turno automatico.";return}
        guard ShiftSchedule.allowed(value) else{if WorkLocationService.shared.automatic{WorkLocationService.shared.stop()};return}
        guard !WorkLocationService.shared.sharing else{return}
        guard WorkLocationService.shared.alwaysAuthorized else{problem="Per l’avvio in secondo piano consenti la posizione Sempre nelle impostazioni.";return}
        let ticket=generation
        do{let result=try await rpc(value,"start");guard !Task.isCancelled,ticket==generation,ShiftSchedule.allowed(value) else{return}
            if result.active,let token=result.token,let until=RomeDate.parse(result.expires_at){try WorkLocationService.shared.start(token:token,expires:until,automatic:true);problem=nil}
        }catch APIError.forbidden {guard ticket==generation else{return};clear();problem="Avvio automatico revocato o scaduto. Accedi e riattivalo."}
        catch{if !Task.isCancelled,ticket==generation{problem="Avvio in attesa di collegamento. Apri l’app per riprovare."}}
    }
    private func schedule(){
        foregroundTimer?.invalidate();foregroundTimer=nil
        guard let value=grant else{return}
        let next=ShiftSchedule.allowed(value) && !WorkLocationService.shared.sharing ? Date().addingTimeInterval(900):ShiftSchedule.nextStart(value)
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier:Self.taskID)
        if let next {let r=BGAppRefreshTaskRequest(identifier:Self.taskID);r.earliestBeginDate=next;try? BGTaskScheduler.shared.submit(r)
            foregroundTimer=Timer.scheduledTimer(withTimeInterval:max(1,next.timeIntervalSinceNow),repeats:false){[weak self]_ in Task{@MainActor in await self?.reconcile()}}
        }
    }
    private func rpc(_ value:AutoTurnGrant,_ action:String)async throws->TurnSession {
        guard let file=Bundle.main.url(forResource:"Cloud",withExtension:"json") else{throw APIError.forbidden};let config=try CloudConfiguration.load(from:file)
        var r=URLRequest(url:config.projectURL.appendingPathComponent("rest/v1/rpc/tf_auto_turn"));r.httpMethod="POST";r.timeoutInterval=15;r.setValue(config.publishableKey,forHTTPHeaderField:"apikey");r.setValue("application/json",forHTTPHeaderField:"Content-Type");r.httpBody=try JSONSerialization.data(withJSONObject:["p_token":value.token,"p_action":action])
        let (data,response)=try await http.data(for:r);let code=(response as? HTTPURLResponse)?.statusCode ?? 0
        if code==401 || code==403{throw APIError.forbidden};guard (200...299).contains(code) else{throw APIError.validation("Collegamento al turno non disponibile.")};return try JSONDecoder().decode(TurnSession.self,from:data)
    }
    private func reminders()async {
        let center=UNUserNotificationCenter.current();center.removePendingNotificationRequests(withIdentifiers:(1...7).map{"shift-morning-\($0)"})
        guard let grant else{return}
        for day in grant.days{var date=DateComponents();date.calendar=ShiftSchedule.calendar;date.timeZone=ShiftSchedule.calendar.timeZone;date.weekday=day%7+1;date.hour=8;date.minute=0
            let c=UNMutableNotificationContent();c.title="Inizia il turno Tuttofare";c.body="Turno 08–18. Apri per controllare o avviare la condivisione con Mattia.";c.sound = .default;c.userInfo=["link":"presence"]
            try? await center.add(UNNotificationRequest(identifier:"shift-morning-\(day)",content:c,trigger:UNCalendarNotificationTrigger(dateMatching:date,repeats:true)))
        }
    }
}
#else
@MainActor final class WorkdayAutomation:ObservableObject {
    static let shared=WorkdayAutomation()
    func register(){};func clear(){};func pause(){};func resumedManually(){}
    func bind(user:String)async{};func reconcile()async{}
}
#endif
