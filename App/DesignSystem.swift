import SwiftUI
import TuttofareCore

enum BrandRadius {
    static let card: CGFloat = 16
    static let control: CGFloat = 12
    static let badge: CGFloat = 10
}

struct BrandFeatureBackground: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .trailing) {
                LinearGradient(colors:[Color(hex:"E21724"),Brand.red],startPoint:.topLeading,endPoint:.bottomTrailing)
                Rectangle().fill(Color.black.opacity(0.10)).frame(width:proxy.size.width * 0.28).rotationEffect(.degrees(25)).offset(x:45)
            }.clipped()
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct Avatar: View {
    let name: String
    var body: some View {
        Text(String(name.prefix(1))).font(BrandFont.subheadline.weight(.semibold)).foregroundStyle(.white)
            .frame(width:40,height:40).background(Color(hex:"242529"),in:Circle()).accessibilityLabel(name)
    }
}
struct Eyebrow: View {
    let title: String
    var body: some View { Text(title.uppercased()).font(BrandFont.caption.weight(.semibold)).tracking(0.8).foregroundStyle(.secondary) }
}
struct SectionHeading: View {
    let title: String
    var subtitle: String = ""
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            Text(title).font(BrandFont.headline).tracking(-0.4)
            if !subtitle.isEmpty { Text(subtitle).font(BrandFont.subheadline).foregroundStyle(.secondary) }
        }
    }
}
// Shared controls keep the same hierarchy on the phone, Mac and every sheet.
struct PrimaryActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(BrandFont.body.weight(.semibold)).multilineTextAlignment(.center)
            .padding(.horizontal,18).padding(.vertical,13).frame(maxWidth:.infinity,minHeight:50)
            .foregroundStyle(isEnabled ? Color.white : Color.secondary)
            .background(isEnabled ? Brand.red.opacity(configuration.isPressed ? 0.84 : 1) : Brand.muted,in:RoundedRectangle(cornerRadius:BrandRadius.control,style:.continuous))
            .contentShape(Rectangle())
    }
}
struct SecondaryActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(BrandFont.subheadline.weight(.semibold)).multilineTextAlignment(.center)
            .padding(.horizontal,14).padding(.vertical,11).frame(minHeight:44)
            .foregroundStyle(isEnabled ? Brand.ink : Color.secondary)
            .background(configuration.isPressed ? Brand.muted : Brand.surface,in:RoundedRectangle(cornerRadius:BrandRadius.control,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:BrandRadius.control,style:.continuous).stroke(Brand.line))
            .contentShape(RoundedRectangle(cornerRadius:BrandRadius.control,style:.continuous))
    }
}
struct SymbolTile:View {
    let symbol:String
    var prominent=false
    var body:some View {
        Image(systemName:symbol).font(.system(size:18,weight:.medium))
            .foregroundStyle(prominent ? Brand.accent : Brand.ink)
            .frame(width:40,height:40).background(prominent ? Brand.tint : Brand.muted,in:RoundedRectangle(cornerRadius:BrandRadius.control,style:.continuous))
            .accessibilityHidden(true)
    }
}
struct ActionFooter:View {
    let title:String
    var symbol="checkmark"
    var busy=false
    var enabled=true
    var hint=""
    let action:()->Void
    var body:some View {
        VStack(spacing:10) {
            if !hint.isEmpty {Text(hint).font(BrandFont.caption).foregroundStyle(.secondary).frame(maxWidth:.infinity,alignment:.leading)}
            Button(action:action) {
                HStack(spacing:10) {
                    if busy {ProgressView().tint(Brand.accent)}
                    Text(busy ? "Salvataggio…" : title)
                    if !busy {Image(systemName:symbol)}
                }
            }.buttonStyle(PrimaryActionStyle()).disabled(busy || !enabled)
        }.padding(16).frame(maxWidth:760).frame(maxWidth:.infinity)
            .background(Brand.surface).overlay(alignment:.top){Divider()}
            .fixedSize(horizontal:false,vertical:true)
    }
}
extension View {
    /// Phone pages keep their reading width; the Mac workspace uses its window.
    @ViewBuilder func workspaceWidth(_ phoneWidth:CGFloat)->some View {
        #if os(macOS)
        self.frame(maxWidth:.infinity,alignment:.leading)
        #else
        self.frame(maxWidth:phoneWidth)
        #endif
    }
    @ViewBuilder func desktopActionWidth(_ width:CGFloat = 220)->some View {
        #if os(macOS)
        self.frame(maxWidth:width,alignment:.leading)
        #else
        self
        #endif
    }
    func brandedForm()->some View {
        self.formStyle(.grouped).scrollContentBackground(.hidden).background(Brand.background)
            .environment(\.defaultMinListRowHeight,50).brandedNavigation()
    }
    @ViewBuilder func brandedList()->some View {
        #if os(iOS)
        self.listStyle(.insetGrouped).scrollContentBackground(.hidden).background(Brand.background)
            .environment(\.defaultMinListRowHeight,50).brandedNavigation()
        #else
        self.listStyle(.inset).scrollContentBackground(.hidden).background(Brand.background)
            .environment(\.defaultMinListRowHeight,46)
        #endif
    }
    @ViewBuilder func brandedNavigation()->some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Brand.surface,for:.navigationBar)
            .toolbar(.visible,for:.navigationBar)
        #else
        self
        #endif
    }
}

/// A single ordered column on phones and balanced cards on a wide Mac window.
struct WorkspaceCards<Content:View>:View {
    var minimum:CGFloat = 360
    var spacing:CGFloat = 14
    var maximumColumns:Int = 3
    @ViewBuilder let content:Content
    @State private var availableWidth:CGFloat = 0
    var body:some View {
        #if os(macOS)
        let count=max(1,min(maximumColumns,Int((availableWidth+spacing)/(minimum+spacing))))
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:spacing,alignment:.top),count:count),alignment:.leading,spacing:spacing){content}
            .frame(maxWidth:.infinity)
            .background(GeometryReader{proxy in Color.clear.preference(key:WorkspaceWidthPreference.self,value:proxy.size.width)})
            .onPreferenceChange(WorkspaceWidthPreference.self){availableWidth=$0}
        #else
        VStack(alignment:.leading,spacing:spacing){content}
        #endif
    }
}
private struct WorkspaceWidthPreference:PreferenceKey {
    static let defaultValue:CGFloat = 0
    static func reduce(value:inout CGFloat,nextValue:()->CGFloat){value=max(value,nextValue())}
}

struct BrandLogoView: View {
    var height:CGFloat = 62
    var body:some View {
        Image("BrandLogo").resizable().scaledToFit().frame(height:height)
            .padding(8).background(.white,in:RoundedRectangle(cornerRadius:BrandRadius.badge))
            .accessibilityLabel("Tuttofare Bergamo")
    }
}
struct TaskBadge: View {
    let task: WorkTask
    var body: some View {
        HStack(spacing:5) {
            Image(systemName: task.state == "done" ? "checkmark.circle" : task.state == "blocked" ? "exclamationmark.circle" : task.state == "waiting" ? "hourglass" : task.state == "planned" ? "calendar" : "circle")
            Text(task.stateLabel)
        }.font(BrandFont.caption.weight(.medium)).padding(.horizontal,10).padding(.vertical,6)
            .foregroundStyle(task.state == "blocked" ? Brand.accent : Color.secondary)
            .background(task.state == "blocked" ? Brand.red.opacity(0.06) : Brand.muted,in:RoundedRectangle(cornerRadius:BrandRadius.badge))
    }
}
struct EmptyPanel: View {
    let title: String
    let detail: String
    var symbol = "checkmark.circle"
    var body: some View {
        HStack(alignment:.top,spacing:13) {
            Image(systemName:symbol).font(BrandFont.title2).foregroundStyle(.secondary)
            VStack(alignment:.leading,spacing:6) { Text(title).font(BrandFont.subheadline.weight(.semibold)); Text(detail).font(BrandFont.caption).foregroundStyle(.secondary) }
            Spacer(minLength:0)
        }.padding(.vertical,10)
    }
}
struct PageIntro: View {
    let symbol: String
    let title: String
    let detail: String
    var body: some View {
        VStack(alignment:.leading,spacing:12) {
            SymbolTile(symbol:symbol,prominent:true)
            Text(title).font(BrandFont.title2.bold()).fixedSize(horizontal:false,vertical:true)
            Text(detail).font(BrandFont.subheadline).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,6)
    }
}

struct PracticeProgress: View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice: Practice
    @State private var expanded=false
    private var stages:[JourneyStage] {PracticeJourney.stages(practice,tasks:store.workspace.tasks)}
    private var current:JourneyStage? {stages.first{$0.state=="current" || $0.state=="stopped"}}
    var body: some View {
        Panel {
            VStack(alignment:.leading,spacing:18) {
                HStack {Eyebrow(title:"Il percorso");Spacer();Text(practice.status=="closed" ? "Concluso":practice.status=="rejected" ? "Non accettato":"Fase \(min((current?.id ?? 0)+1,stages.count)) di \(stages.count)").font(BrandFont.caption.weight(.medium)).foregroundStyle(.secondary)}
                HStack(spacing:7){ForEach(stages){stage in Capsule().fill(stage.state=="done" || stage.state=="current" ? Brand.accent:Brand.muted).frame(height:5)}}.accessibilityHidden(true)
                if let current {HStack(spacing:12){SymbolTile(symbol:current.symbol,prominent:true);VStack(alignment:.leading,spacing:5){Text(current.title).font(BrandFont.headline);Text(current.person).font(BrandFont.subheadline).foregroundStyle(.secondary)}}}
                DisclosureGroup(isExpanded:$expanded) {
                    VStack(alignment:.leading,spacing:0){ForEach(stages){stage in
                        HStack(alignment:.top,spacing:14){
                            VStack(spacing:3){Image(systemName:stage.state=="done" ? "checkmark.circle.fill":stage.state=="stopped" ? "xmark.circle":"circle" ).foregroundStyle(stage.state=="future" ? Color.secondary:Brand.accent).frame(width:22,height:26);if stage.id != stages.count-1{Rectangle().fill(Brand.line).frame(width:1).frame(minHeight:28)}}
                            VStack(alignment:.leading,spacing:5){Text(stage.title).font(BrandFont.subheadline.weight(stage.state=="current" ? .bold:.medium));Text(Person.label(stage.person)).font(BrandFont.caption).foregroundStyle(.secondary)}.padding(.top,3)
                            Spacer(minLength:0)
                            if stage.state=="current"{Text("ORA").font(BrandFont.caption2.bold()).foregroundStyle(Brand.accent).padding(6).background(Brand.tint,in:RoundedRectangle(cornerRadius:BrandRadius.badge))}
                        }.accessibilityElement(children:.combine).accessibilityLabel(stage.title+", "+stage.person+", "+(stage.state=="done" ? "concluso":stage.state=="current" ? "fase attuale":stage.state=="stopped" ? "non accettato":"da affrontare"))
                    }}.padding(.top,14)
                } label:{Text("Tutte le fasi e i responsabili").font(BrandFont.subheadline.weight(.medium))}
            }
        }
    }
}

struct HeroActionStyle:ButtonStyle {
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(BrandFont.subheadline.weight(.semibold)).padding(.horizontal,18).padding(.vertical,15)
            .frame(maxWidth:.infinity,minHeight:50).foregroundStyle(Brand.red)
            .background(Color.white.opacity(configuration.isPressed ? 0.86:1),in:RoundedRectangle(cornerRadius:14,style:.continuous))
            .contentShape(RoundedRectangle(cornerRadius:14,style:.continuous))
    }
}
