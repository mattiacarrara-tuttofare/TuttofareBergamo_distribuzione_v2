import Foundation
import CryptoKit
import Supabase
import TuttofareCore

/// Uses the official SDK's per-user authentication and Keychain session persistence.
/// Only a publishable project key may be bundled. Never add a secret/service role key.
public struct CloudConfiguration: Codable, Sendable {
    public let projectURL: URL
    public let publishableKey: String
    public init(projectURL: URL, publishableKey: String) throws {
        guard projectURL.scheme == "https", projectURL.host == "xrdarqwbhayjfjbshcal.supabase.co",
              projectURL.path.isEmpty || projectURL.path == "/", projectURL.query == nil,
              projectURL.fragment == nil, projectURL.user == nil, projectURL.password == nil,
              publishableKey.hasPrefix("sb_publishable_"), !publishableKey.contains(where: { $0.isWhitespace }) else {
            throw APIError.invalidAddress
        }
        self.projectURL = projectURL; self.publishableKey = publishableKey
    }
    public static func load(from url: URL) throws -> Self {
        let raw = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
        return try Self(projectURL: raw.projectURL, publishableKey: raw.publishableKey)
    }
}

public actor CloudPilot {
    private let client: SupabaseClient
    #if os(macOS)
    private let macAuthStorage: MacAuthStorage
    #endif
    public init(configuration: CloudConfiguration) {
        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.httpCookieStorage = nil
        sessionConfig.urlCache = nil
        sessionConfig.timeoutIntervalForRequest = 30
        #if os(macOS)
        let storage = MacAuthStorage()
        macAuthStorage = storage
        let authStorage: any AuthLocalStorage = storage
        let storageKey: String? = MacAuthStorage.sessionKey
        #else
        let authStorage: any AuthLocalStorage = KeychainLocalStorage()
        let storageKey: String? = nil
        #endif
        client = SupabaseClient(supabaseURL: configuration.projectURL, supabaseKey: configuration.publishableKey,
          options: .init(auth: .init(storage: authStorage, storageKey: storageKey, flowType: .pkce, emitLocalSessionAsInitialSession: true), global: .init(session: URLSession(configuration: sessionConfig))))
    }
    public func requestSignInLink(email: String) async throws {
        #if os(macOS)
        try macAuthStorage.prepareSignIn()
        #endif
        try await client.auth.signInWithOTP(email: email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
          redirectTo: URL(string:"tuttofare-bergamo://auth/callback")!, shouldCreateUser: true)
    }
    public func handleCallback(_ url: URL) async throws -> Workspace {
        guard url.scheme=="tuttofare-bergamo", url.host=="auth",url.path=="/callback",url.user==nil,url.password==nil else {throw APIError.invalidAddress}
        // The SDK exchanges only a PKCE code, using the verifier kept on this device.
        let session = try await client.auth.session(from:url)
        #if os(macOS)
        try macAuthStorage.verifySavedSession(session)
        #endif
        do { return try await workspace() }
        catch { try? await client.auth.signOut(scope: .local); throw error }
    }
    public func workspace() async throws -> Workspace {
        do {
            #if os(macOS)
            try macAuthStorage.verifyReadable()
            #endif
            let session = try await client.auth.session
            #if os(macOS)
            try macAuthStorage.verifySavedSession(session)
            #endif
            #if os(iOS)
            let platform="ios",label="iPhone / iPad"
            #else
            let platform="macos",label="Mac"
            #endif
            try await client.rpc("tf_device_session",params:["p_platform":platform,"p_label":label]).execute()
            return try await client.rpc("tf_workspace_current").execute().value
        }
        catch let error as PostgrestError where error.code == "42501" { throw APIError.forbidden }
        catch let error as PostgrestError where ["PGRST301","PGRST302","PGRST303"].contains(error.code ?? "") {throw APIError.signInRequired}
        catch let error as AuthError where [.sessionNotFound,.sessionExpired,.refreshTokenNotFound,.refreshTokenAlreadyUsed,.userBanned,.userNotFound,.badJWT,.invalidJWT].contains(error.errorCode) {throw APIError.signInRequired}
    }
    public func registerDevice(token:String,environment:String,enabled:Bool) async throws {
        struct Params:Encodable{let p_token,p_environment:String;let p_enabled:Bool}
        try await client.rpc("tf_register_device",params:Params(p_token:token,p_environment:environment,p_enabled:enabled)).execute()
    }
    public func dailyAgenda(day:String,person:String?) async throws -> [DailyReportEntry] {
        struct Params:Encodable {let p_day:String;let p_person:String?}
        return try await client.rpc("tf_daily_agenda",params:Params(p_day:day,p_person:person)).execute().value
    }
    public func dailyHistory(practice:String) async throws -> [DailyReportEntry] {
        try await client.rpc("tf_daily_history",params:["p_practice":practice]).execute().value
    }
    public func saveDaily(id:String,change:String,version:Int,data:[String:String]) async throws -> DailyReportEntry {
        struct Params:Encodable {let p_id,p_change_id:String;let p_version:Int;let p_data:[String:String]}
        return try await client.rpc("tf_daily_report",params:Params(p_id:id,p_change_id:change,p_version:version,p_data:data)).execute().value
    }
    public func devices() async throws -> [ConnectedDevice] {try await client.rpc("tf_devices").execute().value}
    public func revokeDevice(_ id:String)async throws {try await client.rpc("tf_revoke_device",params:["p_id":id]).execute()}
    public func protectionStatus() async throws -> ProtectionStatus {try await client.rpc("tf_security_status").execute().value}
    public func turn(_ action:String,data:[String:String]=[:])async throws->TurnSession {
        struct Params:Encodable {let p_action:String;let p_data:[String:String]}
        return try await client.rpc("tf_turn",params:Params(p_action:action,p_data:data)).execute().value
    }
    public func enableAutomaticTurn(days:[Int])async throws->AutoTurnGrant {
        struct Params:Encodable {let p_days:[Int];let p_platform="ios";let p_ack=true}
        return try await client.rpc("tf_enable_auto_turn",params:Params(p_days:days)).execute().value
    }
    public func signOut() async throws {
        try await client.auth.signOut(scope: .local)
        #if os(macOS)
        try macAuthStorage.verifySignedOut()
        #endif
    }
    public func book(_ draft: BookingDraft) async throws -> String {
        try draft.validate()
        struct Booking: Encodable {
            let first_name, last_name, address, title, phone, notes, special, surveyor, survey_at, contact_name, contact_phone: String
            let minutes: Int
            let all_day:Bool
            let end_day:String?
            let customer_id:String?
            let intake_type:String
            let trades:[String]
        }
        struct Params: Encodable { let p_id: String; let p_data: Booking }
        struct Result: Decodable { let id: String }
        let result: Result = try await client.rpc("tf_book_survey", params: Params(p_id: draft.id,
          p_data: Booking(first_name: draft.firstName, last_name: draft.lastName, address: draft.address,
            title: draft.request, phone: draft.phone, notes: draft.notes, special: draft.special,
            surveyor: draft.surveyor.rawValue, survey_at: RomeDate.string(draft.date), contact_name:draft.contactName, contact_phone:draft.contactPhone, minutes: draft.minutes,all_day:draft.allDay,end_day:draft.allDay ? PersonalAgenda.day(draft.date.addingTimeInterval(Double(draft.minutes*60)-1)):nil,customer_id:draft.customerID,intake_type:draft.intakeType,trades:draft.trades))).execute().value
        return result.id
    }
    public func saveParties(id:String,change:String,version:Int,billing:PartyDetails,owner:PartyDetails,matches:Bool?,verify:Bool) async throws {
        struct Data:Encodable {let billing,owner:PartyDetails;let owner_same:Bool?;let verify_owner:Bool}
        struct Params:Encodable {let p_id,p_change_id:String;let p_version:Int;let p_data:Data}
        try await client.rpc("tf_practice_parties",params:Params(p_id:id,p_change_id:change,p_version:version,p_data:Data(billing:billing,owner:owner,owner_same:matches,verify_owner:verify))).execute()
    }
    public func saveCustomer(_ customer:Customer,change:String,first:String,last:String,address:String,phone:String,email:String,notes:String,billing:PartyDetails) async throws {
        struct Data:Encodable {let first_name,last_name,address,phone,email,notes:String;let billing:PartyDetails}
        struct Params:Encodable {let p_id,p_change_id:String;let p_version:Int;let p_data:Data}
        try await client.rpc("tf_customer",params:Params(p_id:customer.id,p_change_id:change,p_version:customer.version ?? 0,p_data:Data(first_name:first,last_name:last,address:address,phone:phone,email:email,notes:notes,billing:billing))).execute()
    }
    public func saveSurvey(id: String, changeID: String, version: Int, notes: String, trades: [String], finish: Bool = false) async throws {
        struct Params: Encodable { let p_id, p_change_id: String; let p_version: Int; let p_notes: String; let p_trades: [String] }
        try await client.rpc(finish ? "tf_finish_survey" : "tf_save_survey", params: Params(p_id:id,p_change_id:changeID,p_version:version,p_notes:notes,p_trades:trades)).execute()
    }
    public func reply(id: String, task: String, text: String) async throws {
        struct Params: Encodable { let p_id, p_task, p_text: String }
        try await client.rpc("tf_message", params: Params(p_id:id,p_task:task,p_text:text)).execute()
    }
    public func advance(practice: String, changeID: String, version: Int, action: String, data: [String:String]) async throws {
        struct Params: Encodable { let p_id,p_change_id: String; let p_version: Int; let p_action: String; let p_data: [String:String] }
        try await client.rpc("tf_workflow", params:Params(p_id:practice,p_change_id:changeID,p_version:version,p_action:action,p_data:data)).execute()
    }
    public func rescheduleSurvey(practice:String,changeID:String,version:Int,data:[String:String]) async throws {
        struct Params:Encodable {let p_id,p_change_id:String;let p_version:Int;let p_data:[String:String]}
        try await client.rpc("tf_reschedule_survey",params:Params(p_id:practice,p_change_id:changeID,p_version:version,p_data:data)).execute()
    }
    public func operation(_ endpoint:String,id:String,changeID:String,version:Int,action:String,data:[String:String]) async throws {
        guard ["tf_technical_review","tf_practice_priority","tf_agenda_change","tf_existing_work","tf_calendar","tf_reminder","tf_field","tf_equipment","tf_reservation","tf_customer","tf_practice_details","tf_todo","tf_scope","tf_material_check"].contains(endpoint) else {throw APIError.forbidden}
        struct Params:Encodable {let p_id,p_change_id:String;let p_version:Int;let p_action:String?;let p_data:[String:String]}
        try await client.rpc(endpoint,params:Params(p_id:id,p_change_id:changeID,p_version:version,p_action:["tf_equipment","tf_customer","tf_practice_details"].contains(endpoint) ? nil:action,p_data:data)).execute()
    }
    public func preferences(_ value:CalendarPreferences) async throws {
        struct Params:Encodable {let p_data:CalendarPreferences}
        try await client.rpc("tf_preferences",params:Params(p_data:value)).execute()
    }
    public func signReport(id:String,report:String,signer:String,strokes:[[InkPoint]],waiver:String,consent:Bool) async throws {
        struct Params:Encodable {let p_id,p_report,p_signer:String;let p_strokes:[[InkPoint]];let p_waiver:String;let p_consent:Bool}
        try await client.rpc("tf_signature",params:Params(p_id:id,p_report:report,p_signer:signer,p_strokes:strokes,p_waiver:waiver,p_consent:consent)).execute()
    }
    public func signatureCopy(_ id:String) async throws -> SignatureCopy {
        struct Params:Encodable {let p_id:String}
        let copy:SignatureCopy=try await client.rpc("tf_signature_copy",params:Params(p_id:id)).execute().value
        guard let canonical=copy.canonical,SHA256.hash(data:Data(canonical.utf8)).map({String(format:"%02x",$0)}).joined()==copy.digest else{throw APIError.validation("La copia del rapporto non supera il controllo di integrità.")}
        return copy
    }
    public func readAlert(_ id:Int) async throws {struct Params:Encodable {let p_id:Int};try await client.rpc("tf_read_alert",params:Params(p_id:id)).execute()}
    public func uploadFile(id:String,context:AttachmentContext,category:String,filename:String,mime:String,phase:String,data:Data) async throws {
        struct Params:Encodable {let p_id:String;let p_data:[String:String]}
        struct Prepared:Decodable {let id,path:String}
        struct Finish:Encodable {let p_id:String}
        guard (1...20_971_520).contains(data.count) else {throw APIError.validation("Scegli un file fino a 20 MB.")}
        let fields=context.fields.merging(["category":category,"filename":filename,"mime":mime,"size":String(data.count),"phase":phase]){_,new in new}
        let prepared:Prepared = try await client.rpc("tf_prepare_attachment",params:Params(p_id:id,p_data:fields)).execute().value
        do {try await client.storage.from("tuttofare-private").upload(prepared.path,data:data,options:FileOptions(cacheControl:"0",contentType:mime,upsert:false))}
        catch {
            // A lost response after successful upload is safe to retry: no overwrite is allowed.
            do {try await client.rpc("tf_finish_file",params:Finish(p_id:id)).execute();return}
            catch {throw error}
        }
        try await client.rpc("tf_finish_file",params:Finish(p_id:id)).execute()
    }
    public func backupStatus()async throws->CloudBackupStatus {try await client.rpc("tf_backup_status").execute().value}
    public func backup()async throws->BackupPayload {
        struct Export:Decodable{let canonical,digest:String}
        let exported:Export=try await client.rpc("tf_export_backup").execute().value
        guard BackupArchive.hash(Data(exported.canonical.utf8))==exported.digest,let json=try JSONSerialization.jsonObject(with:Data(exported.canonical.utf8)) as? [String:Any],let tables=json["tables"] as? [String:Any],let metadata=tables["files"] as? [[String:Any]] else{throw APIError.validation("Backup dati non valido.")}
        guard metadata.reduce(0,{$0+($1["size"] as? Int ?? 0)})<=200_000_000 else{throw APIError.validation("Gli allegati superano il limite del backup nell’app. Serve un’esportazione assistita dal cloud.")}
        var assets:[BackupAsset]=[]
        for file in metadata {guard let id=file["id"] as? String else{throw APIError.validation("Allegato senza riferimento.")};let(data,_,_)=try await downloadFile(id:id);assets.append(BackupAsset(id:id,bytes:data))}
        let result=BackupPayload(canonical:exported.canonical,digest:exported.digest,files:assets);try BackupArchive.validate(result);return result
    }
    public func downloadFile(id:String) async throws -> (Data,String,String) {
        struct Params:Encodable {let p_id:String}
        struct Location:Decodable {let path,filename,mime:String;let size:Int}
        let location:Location=try await client.rpc("tf_file_location",params:Params(p_id:id)).execute().value
        let data=try await client.storage.from("tuttofare-private").download(path:location.path)
        guard data.count==location.size && data.count<=20_971_520 else {throw APIError.validation("Il file scaricato non è completo. Riprova.")}
        return (data,location.filename,location.mime)
    }
}
