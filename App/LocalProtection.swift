import SwiftUI
import LocalAuthentication

@MainActor final class LocalProtection:ObservableObject {
    @Published private(set) var enabled=UserDefaults.standard.bool(forKey:"tuttofare.deviceLock")
    @Published private(set) var locked=true
    @Published private(set) var active=false
    @Published private(set) var authenticating=false
    @Published var problem:String?
    #if os(iOS)
    private var covers:[UIView]=[]
    private var hosts:[UIViewController]=[]
    #else
    private var covers:[NSView]=[]
    #endif
    func phase(_ phase:ScenePhase){
        active=phase == .active
        if phase == .background && enabled{locked=true}
        showCover(!active || enabled && locked)
    }
    func configure(_ value:Bool)async {
        guard value != enabled else{return}
        if await authenticate(){enabled=value;locked=false;UserDefaults.standard.set(value,forKey:"tuttofare.deviceLock");showCover(!active)}
    }
    func unlock()async {if await authenticate(){locked=false;showCover(!active)}}
    private func authenticate()async->Bool {
        guard !authenticating else{return false};authenticating=true;defer{authenticating=false}
        problem=nil;let context=LAContext();context.localizedCancelTitle="Annulla"
        var error:NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication,error:&error) else{problem="Imposta prima il codice di sblocco del dispositivo. L’app usa Face ID, impronta o quel codice.";return false}
        do{return try await context.evaluatePolicy(.deviceOwnerAuthentication,localizedReason:"Proteggi i dati di Tuttofare Bergamo.")}
        catch{problem="Sblocco non completato. Puoi riprovare con Face ID, impronta o codice del dispositivo.";return false}
    }
    private func showCover(_ show:Bool){
        if !show{covers.forEach{$0.removeFromSuperview()};covers=[]
            #if os(iOS)
            hosts=[]
            #endif
            return}
        guard covers.isEmpty else{return}
        #if os(iOS)
        for window in UIApplication.shared.connectedScenes.compactMap({$0 as? UIWindowScene}).flatMap(\.windows) where window.rootViewController != nil {
            let host=UIHostingController(rootView:ProtectionCover(service:self));let view=host.view!;view.frame=window.bounds;view.autoresizingMask=[.flexibleWidth,.flexibleHeight];view.backgroundColor = .systemBackground;window.addSubview(view);covers.append(view);hosts.append(host)
        }
        #else
        for window in NSApp.windows {guard let content=window.contentView else{continue};let view=NSHostingView(rootView:ProtectionCover(service:self));view.frame=content.bounds;view.autoresizingMask=[.width,.height];content.addSubview(view);covers.append(view)}
        #endif
    }
}
private struct ProtectionCover:View {
    @ObservedObject var service:LocalProtection
    var body:some View {
        VStack(spacing:22){
            Image("BrandLogo").resizable().scaledToFit().frame(width:220,height:90)
            Image(systemName:"lock.shield").font(.system(size:38)).foregroundStyle(Brand.accent)
            Text("Il tuo lavoro è riservato").font(BrandFont.title2.bold())
            if service.active {
                Button(service.authenticating ? "Verifica in corso…":"Sblocca Tuttofare"){Task{await service.unlock()}}
                    .buttonStyle(PrimaryActionStyle()).disabled(service.authenticating).frame(maxWidth:300)
                if let problem=service.problem {Text(problem).font(BrandFont.subheadline).multilineTextAlignment(.center).frame(maxWidth:350)}
            }
        }.padding(30).frame(maxWidth:.infinity,maxHeight:.infinity).background(Brand.background)
    }
}
