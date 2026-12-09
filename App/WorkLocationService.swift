import Foundation
import CoreLocation
import SwiftUI
import TuttofareCloud
import TuttofareCore

#if os(iOS)
@MainActor final class WorkLocationService:NSObject,ObservableObject,@preconcurrency CLLocationManagerDelegate {
    static let shared=WorkLocationService()
    @Published private(set) var sharing=false
    @Published private(set) var authorized=false
    @Published private(set) var alwaysAuthorized=false
    private(set) var automatic=false
    @Published var problem:String?
    private let manager=CLLocationManager()
    private var token:String?
    private var expires:Date?
    private var timer:Timer?
    private var lastSent=Date.distantPast
    private var request:Task<Void,Never>?
    private var config:CloudConfiguration?
    private let http=URLSession(configuration:.ephemeral)
    override init(){super.init();manager.delegate=self;manager.desiredAccuracy=kCLLocationAccuracyHundredMeters;manager.distanceFilter=kCLDistanceFilterNone;authorized=[.authorizedAlways,.authorizedWhenInUse].contains(manager.authorizationStatus);alwaysAuthorized=manager.authorizationStatus == .authorizedAlways}
    func permission(){manager.requestWhenInUseAuthorization()}
    func automaticPermission(){if authorized{manager.requestAlwaysAuthorization()}else{manager.requestWhenInUseAuthorization()}}
    func start(token:String,expires:Date,automatic:Bool=false)throws {
        guard authorized,expires>Date(),let url=Bundle.main.url(forResource:"Cloud",withExtension:"json") else{throw APIError.validation("Controlla il permesso di posizione e l’orario di lavoro.")}
        stop();config=try CloudConfiguration.load(from:url);self.token=token;self.expires=expires;self.automatic=automatic;sharing=true;problem=nil;lastSent = .distantPast
        #if os(iOS)
        manager.allowsBackgroundLocationUpdates=true;manager.showsBackgroundLocationIndicator=true;manager.pausesLocationUpdatesAutomatically=false
        #endif
        manager.startUpdatingLocation()
        timer=Timer.scheduledTimer(withTimeInterval:max(1,expires.timeIntervalSinceNow),repeats:false){[weak self]_ in Task{@MainActor in self?.stop()}}
    }
    func stop(){
        let oldToken=token,oldConfig=config
        manager.stopUpdatingLocation();timer?.invalidate();timer=nil;request?.cancel();request=nil;token=nil;expires=nil;sharing=false;automatic=false;config=nil
        if let oldToken,let oldConfig {Task {
            var r=URLRequest(url:oldConfig.projectURL.appendingPathComponent("rest/v1/rpc/tf_location_stop"));r.httpMethod="POST";r.setValue(oldConfig.publishableKey,forHTTPHeaderField:"apikey");r.setValue("application/json",forHTTPHeaderField:"Content-Type");r.httpBody=try? JSONSerialization.data(withJSONObject:["p_token":oldToken]);r.timeoutInterval=15
            _ = try? await http.data(for:r)
        }}
    }
    func locationManagerDidChangeAuthorization(_ manager:CLLocationManager){authorized=[.authorizedAlways,.authorizedWhenInUse].contains(manager.authorizationStatus);alwaysAuthorized=manager.authorizationStatus == .authorizedAlways;if !authorized || (automatic && !alwaysAuthorized){stop()}}
    func locationManager(_ manager:CLLocationManager,didFailWithError error:Error){problem="Posizione non disponibile. Controlla i servizi di localizzazione."}
    func locationManager(_ manager:CLLocationManager,didUpdateLocations locations:[CLLocation]){
        guard let expires,Date()<expires else{stop();return}
        guard let last=locations.last,last.horizontalAccuracy>=0,last.horizontalAccuracy<=200,abs(last.timestamp.timeIntervalSinceNow)<120,Date().timeIntervalSince(lastSent)>30,let token,let config else{return}
        lastSent=Date()
        let body:[String:Any]=["p_token":token,"p_lat":last.coordinate.latitude,"p_lon":last.coordinate.longitude,"p_accuracy":last.horizontalAccuracy,"p_captured":RomeDate.string(last.timestamp)]
        request=Task{[weak self] in
            do {
                var r=URLRequest(url:config.projectURL.appendingPathComponent("rest/v1/rpc/tf_location_update"));r.httpMethod="POST";r.setValue(config.publishableKey,forHTTPHeaderField:"apikey");r.setValue("application/json",forHTTPHeaderField:"Content-Type");r.httpBody=try JSONSerialization.data(withJSONObject:body);r.timeoutInterval=20
                let (_,response)=try await http.data(for:r)
                guard !Task.isCancelled else{return}
                if let http=response as? HTTPURLResponse {
                    if [401,403].contains(http.statusCode){self?.stop();self?.problem="Condivisione terminata. Rientra nell’app per riavviarla."}
                    else if !(200...299).contains(http.statusCode){self?.problem="Posizione non aggiornata nel cloud. Riprovo al prossimo aggiornamento."}
                    else{self?.problem=nil}
                }
            }catch{if !Task.isCancelled{self?.problem="Senza connessione: la posizione non viene inviata."}}
        }
    }
}
#else
/// The office Mac can view the team, but never collects the Mac's location.
@MainActor final class WorkLocationService:ObservableObject {
    static let shared=WorkLocationService()
    @Published private(set) var sharing=false
    @Published private(set) var authorized=false
    @Published var problem:String?
    func permission(){}
    func stop(){}
    func start(token:String,expires:Date)throws{throw APIError.validation("Avvia il turno dall’app sul telefono.")}
}
#endif
