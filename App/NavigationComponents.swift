import SwiftUI
import TuttofareCore

struct AppSearchField:View {
    let prompt:String
    @Binding var text:String
    var body:some View {
        HStack(spacing:12) {
            Image(systemName:"magnifyingglass").foregroundStyle(Brand.accent)
            TextField(prompt,text:$text).font(BrandFont.subheadline).accessibilityLabel(prompt)
            if !text.isEmpty {Button{text=""}label:{Image(systemName:"xmark.circle.fill").frame(width:32,height:32)}.buttonStyle(.plain).accessibilityLabel("Cancella ricerca")}
        }.padding(.horizontal,16).frame(minHeight:56).background(Brand.surface,in:RoundedRectangle(cornerRadius:BrandRadius.card)).overlay(RoundedRectangle(cornerRadius:BrandRadius.card).stroke(Brand.line))
    }
}
struct ClientPhaseStrip:View {
    let practice:Practice
    var body:some View {
        HStack(alignment:.top,spacing:5) {
            ForEach(Array(ClientAgenda.phases.enumerated()),id:\.offset){i,title in
                VStack(alignment:.leading,spacing:6){Capsule().fill(i==ClientAgenda.phase(practice) ? Color(hex:practice.workKindColorHex):Brand.line).frame(height:4);Text(title).font(.system(size:10,weight:i==ClientAgenda.phase(practice) ? .bold:.regular)).foregroundStyle(i==ClientAgenda.phase(practice) ? Brand.ink:Color.secondary).minimumScaleFactor(0.8).lineLimit(1)}.frame(maxWidth:.infinity,alignment:.leading)
            }
        }.accessibilityElement(children:.ignore).accessibilityLabel("Fase attuale: "+practice.stageLabel)
    }
}
struct ClientDirectoryCard:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    var body:some View {
        let p=practice,step=PracticeGuide.next(p,in:store.workspace,as:store.person)
        NavigationLink(value:Destination.practice(p.id)) {
            VStack(alignment:.leading,spacing:12) {
                HStack(alignment:.top){VStack(alignment:.leading,spacing:4){Text(p.surnameFirst).font(BrandFont.title3.bold()).foregroundStyle(Brand.ink);Text(p.title).font(BrandFont.subheadline).foregroundStyle(.secondary)};Spacer(minLength:8);Image(systemName:"chevron.right").font(BrandFont.caption.weight(.bold)).foregroundStyle(.secondary)}
                HStack{Text(p.stageLabel).font(BrandFont.subheadline.weight(.semibold)).foregroundStyle(Color(hex:p.workKindColorHex));Spacer(minLength:4);if p.urgent==true{Label("Urgente",systemImage:"flag.fill").font(BrandFont.caption.bold()).foregroundStyle(Brand.accent)}}
                ClientPhaseStrip(practice:p)
                if let date=ClientAgenda.date(p,in:store.workspace) {Label{Text((ClientAgenda.followupDate(p) != nil ? "Sollecito: ":"")+date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()))}icon:{Image(systemName:"calendar")}.font(BrandFont.caption).foregroundStyle(.secondary)}else{Label("Appuntamento da fissare",systemImage:"calendar.badge.plus").font(BrandFont.caption).foregroundStyle(.secondary)}
                if p.directoryGroup != "Archivio" {Divider();HStack(alignment:.top,spacing:10){Image(systemName:"arrow.turn.down.right").foregroundStyle(Brand.accent);VStack(alignment:.leading,spacing:4){Text(step.responsible.isEmpty ? "Prossimo passo":"Se ne occupa "+Person.label(step.responsible)).font(BrandFont.caption.bold()).foregroundStyle(Brand.accent);Text(step.title).font(BrandFont.subheadline).foregroundStyle(Brand.ink)}}}
            }.padding(18).frame(maxWidth:.infinity,alignment:.leading).background(Brand.surface,in:RoundedRectangle(cornerRadius:BrandRadius.card)).overlay(RoundedRectangle(cornerRadius:BrandRadius.card).stroke(p.urgent==true ? Brand.accent.opacity(0.4):Brand.line))
        }.buttonStyle(.plain)
    }
}
