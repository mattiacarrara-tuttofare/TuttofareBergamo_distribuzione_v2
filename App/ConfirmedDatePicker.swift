import SwiftUI
import TuttofareCore

/// One explicit confirmation closes the whole editor; no nested date/time popovers.
struct ConfirmedDatePicker:View {
    let title:String
    @Binding var selection:Date
    var range:ClosedRange<Date> = Date.distantPast...Date.distantFuture
    var dateOnly=false
    var compact=false
    @State private var presented=false
    init(_ title:String,selection:Binding<Date>,in range:ClosedRange<Date> = Date.distantPast...Date.distantFuture,dateOnly:Bool=false,compact:Bool=false){
        self.title=title;self._selection=selection;self.range=range;self.dateOnly=dateOnly;self.compact=compact
    }
    private var label:String {
        let f=DateFormatter();f.locale=Locale(identifier:"it_IT");f.timeZone=RomeDate.calendar.timeZone
        f.dateFormat=dateOnly ? "d MMM yyyy":"d MMM yyyy · HH:mm";return f.string(from:selection)
    }
    var body:some View {
        Button {presented=true} label:{
            HStack(spacing:10){
                if !compact {Text(title).foregroundStyle(Brand.ink);Spacer(minLength:8)}
                Text(label).font(BrandFont.subheadline.weight(.semibold)).foregroundStyle(Brand.accent).lineLimit(1).minimumScaleFactor(0.85)
                Image(systemName:"calendar").foregroundStyle(Brand.accent)
            }.frame(minHeight:44)
        }.buttonStyle(.plain).accessibilityLabel(title).accessibilityValue(label)
            .sheet(isPresented:$presented){DateTimeEditor(title:title,initial:selection,range:range,dateOnly:dateOnly){selection=$0}}
    }
}

private struct DateTimeEditor:View {
    @Environment(\.dismiss) private var dismiss
    let title:String
    let range:ClosedRange<Date>
    let dateOnly:Bool
    let confirm:(Date)->Void
    @State private var day:Date
    @State private var hour:Int
    @State private var minute:Int
    init(title:String,initial:Date,range:ClosedRange<Date>,dateOnly:Bool,confirm:@escaping(Date)->Void){
        self.title=title;self.range=range;self.dateOnly=dateOnly;self.confirm=confirm
        _day=State(initialValue:initial);_hour=State(initialValue:RomeDate.calendar.component(.hour,from:initial));_minute=State(initialValue:RomeDate.calendar.component(.minute,from:initial))
    }
    private var chosen:Date? {
        guard let date=DateTimeSelection.date(day:day,hour:dateOnly ? 12:hour,minute:dateOnly ? 0:minute),range.contains(date) else{return nil};return date
    }
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:16){
                    DatePicker("Giorno",selection:$day,displayedComponents:.date).datePickerStyle(.graphical)
                        .tint(Brand.accent)
                    if !dateOnly {
                        Text("Orario").font(BrandFont.headline)
                        HStack(spacing:12){
                            Picker("Ore",selection:$hour){ForEach(0..<24,id:\.self){Text(String(format:"%02d",$0)).tag($0)}}.accessibilityLabel("Ore")
                            Text(":").font(BrandFont.title)
                            Picker("Minuti",selection:$minute){ForEach(0..<60,id:\.self){Text(String(format:"%02d",$0)).tag($0)}}.accessibilityLabel("Minuti")
                        }
                        #if os(iOS)
                        .pickerStyle(.wheel).frame(height:130).clipped()
                        #else
                        .pickerStyle(.menu).controlSize(.large)
                        #endif
                    }
                    if chosen == nil {Text("Scegli una data e un orario validi nell’intervallo previsto.").font(BrandFont.caption).foregroundStyle(Brand.accent)}
                }.padding(20)
            }.background(Brand.background).navigationTitle(dateOnly ? "Scegli il giorno":"Scegli data e ora")
                .toolbar {ToolbarItem(placement:.cancellationAction){Button("Annulla"){dismiss()}}}
                .safeAreaInset(edge:.bottom,spacing:0){
                    Button(dateOnly ? "Conferma giorno":"Conferma data e ora") {
                        if let chosen {confirm(chosen);dismiss()}
                    }.buttonStyle(PrimaryActionStyle()).disabled(chosen == nil).padding(20).background(Brand.surface)
                }
        }.environment(\.locale,Locale(identifier:"it_IT")).environment(\.calendar,RomeDate.calendar).environment(\.timeZone,RomeDate.calendar.timeZone)
        #if os(macOS)
        .frame(width:440,height:570)
        #else
        .presentationDetents([.large])
        #endif
    }
}
