import SwiftUI
import TuttofareCore

struct CalendarPeriodPicker:View {
    @Binding var value:CalendarPeriod
    var body:some View {
        Toggle("Tutto il giorno",isOn:Binding(get:{value.allDay},set:{value.setAllDay($0)}))
        ConfirmedDatePicker(value.allDay ? "Dal giorno":"Inizio",selection:Binding(get:{value.start},set:{value.moveStart(to:$0)}),dateOnly:value.allDay)
        ConfirmedDatePicker(value.allDay ? "Fino al giorno · incluso":"Fine",selection:$value.end,dateOnly:value.allDay)
        if value.allDay {
            HStack {ForEach([1,5,7],id:\.self){n in Button(n==1 ? "Un giorno":"\(n) giorni"){value.end=RomeDate.calendar.date(byAdding:.day,value:n-1,to:value.start)!}.buttonStyle(.bordered)}}
            Text("Tutti i giorni selezionati saranno occupati, compresa la data finale.").font(BrandFont.caption).foregroundStyle(.secondary)
        }
        if !value.valid {Label("Controlla inizio e fine: massimo 31 giorni, intervalli di 15 minuti.",systemImage:"exclamationmark.circle").font(BrandFont.caption).foregroundStyle(Brand.accent)}
    }
}
