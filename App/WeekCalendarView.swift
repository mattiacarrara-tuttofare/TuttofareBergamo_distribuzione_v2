import SwiftUI
import TuttofareCore

/// A full-width week: the seven days never require horizontal scrolling.
struct WeekCalendarGrid: View {
    let days: [Date]
    let events: [AgendaEvent]
    let settings: CalendarPreferences
    let allHours: Bool
    let canCreate: Bool
    let open: (AgendaEvent) -> Void
    let selectDay: (Date) -> Void
    let create: (Date) -> Void
    let move: (AgendaEvent,Date) -> Void
    private let gutter: CGFloat = 40
    private var hourHeight: CGFloat {
        #if os(macOS)
        64
        #else
        88
        #endif
    }
    private var fullBlocks: [CalendarBlock] { days.flatMap { CalendarLayout.blocks(events, day: $0, startHour: 0, endHour: 24) } }
    private var firstHour: Int { allHours ? 0 : min(settings.start_hour, Int((fullBlocks.map(\.topMinutes).min() ?? Double(settings.start_hour * 60)) / 60)) }
    private var lastHour: Int { allHours ? 24 : max(settings.end_hour, Int(ceil((fullBlocks.map { $0.topMinutes + $0.duration }.max() ?? Double(settings.end_hour * 60)) / 60))) }
    var body: some View {
        GeometryReader { geometry in
            let column = max(1, (geometry.size.width - gutter) / CGFloat(max(1, days.count)))
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    Color.clear.frame(width: gutter, height: 62)
                    ForEach(days, id: \.self) { day in dayHeader(day, width: column) }
                }.background(Brand.surface).overlay(alignment: .bottom) { Divider() }
                if days.contains(where:{!wholeDay($0).isEmpty}) {
                    ScrollView(.vertical) {
                        HStack(alignment:.top,spacing:0) {
                            Text("Tutto\nil giorno").font(.system(size:9)).foregroundStyle(.secondary).frame(width:gutter)
                            ForEach(days,id:\.self){day in
                                VStack(spacing:3){ForEach(wholeDay(day)){event in
                                    let hex=event.person.isEmpty || !event.special.isEmpty ? settings.special:event.person=="Ale" ? settings.ale:event.person=="Mattia" ? settings.mattia:settings.fabiColor
                                    Button{open(event)}label:{Text(event.title).font(.system(size:11,weight:.semibold)).lineLimit(2).padding(4).frame(maxWidth:.infinity,alignment:.leading).foregroundStyle(CalendarEventContrast.color(hex)).background(Color(hex:hex),in:RoundedRectangle(cornerRadius:5))}.buttonStyle(.plain).draggable(event.id).accessibilityLabel(event.title+", tutto il giorno, "+Person.label(event.person))
                                }}.padding(.horizontal,1).frame(width:column)
                            }
                        }.padding(.vertical,5)
                    }.frame(height:min(120,CGFloat(days.map{wholeDay($0).count}.max() ?? 0)*40+10)).background(Brand.surface).overlay(alignment:.bottom){Divider()}
                }
                ScrollView(.vertical) {
                    HStack(alignment: .top, spacing: 0) {
                        VStack(spacing: 0) {
                            ForEach(firstHour..<lastHour, id: \.self) { hour in
                                Text(String(format: "%02d:00", hour)).font(.system(size: 10, weight: .medium)).monospacedDigit().foregroundStyle(.secondary)
                                    .frame(width: gutter - 5, height: hourHeight, alignment: .topTrailing).offset(y: -6)
                            }
                        }.frame(width: gutter)
                        ForEach(days, id: \.self) { day in dayColumn(day, width: column) }
                    }.padding(.top, 10).padding(.bottom, 30)
                }.background(Brand.surface)
            }
        }
    }
    private func wholeDay(_ day:Date)->[AgendaEvent] {
        let start=RomeDate.calendar.startOfDay(for:day),end=RomeDate.calendar.date(byAdding:.day,value:1,to:start)!
        return events.filter{$0.allDay && $0.starts<end && $0.ends>start}
    }
    private func dayHeader(_ day: Date, width: CGFloat) -> some View {
        let today = RomeDate.calendar.isDateInToday(day)
        let weekday = ["D", "L", "M", "M", "G", "V", "S"][RomeDate.calendar.component(.weekday, from: day) - 1]
        return Button { selectDay(day) } label: {
            VStack(spacing: 4) {
                #if os(macOS)
                Text(day,format:.dateTime.weekday(.wide)).font(BrandFont.caption.weight(.medium)).foregroundStyle(today ? Brand.accent : .secondary)
                #else
                Text(weekday).font(.system(size: 11, weight: .medium)).foregroundStyle(today ? Brand.accent : .secondary)
                #endif
                Text("\(RomeDate.calendar.component(.day, from: day))").font(.system(size: 21, weight: today ? .semibold : .regular))
                    .foregroundStyle(today ? .white : Brand.ink).frame(width: 33, height: 33)
                    .background(today ? Brand.red : .clear, in: Circle())
            }.frame(width: width, height: 62)
        }.buttonStyle(.plain).accessibilityLabel("Apri " + day.formatted(.dateTime.weekday(.wide).day().month()))
    }
    private func dayColumn(_ day: Date, width: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                ForEach(firstHour..<lastHour, id: \.self) { hour in
                    Button {
                        if let value = RomeDate.calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) { create(value) }
                    } label: {
                        Rectangle().fill(Brand.surface).overlay(alignment: .top) { Rectangle().fill(Brand.line).frame(height: 0.7) }
                    }.buttonStyle(.plain).frame(width: width, height: hourHeight).disabled(!canCreate)
                        .accessibilityLabel("Nuovo appuntamento, " + day.formatted(.dateTime.weekday(.wide)) + ", ore \(hour)")
                }
            }
            ForEach(CalendarLayout.blocks(events, day: day, startHour: firstHour, endHour: lastHour)) { block in
                appointment(block, width: width)
            }
            if RomeDate.calendar.isDateInToday(day) {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    let parts = RomeDate.calendar.dateComponents([.hour, .minute], from: context.date)
                    let minute = Double((parts.hour ?? 0) * 60 + (parts.minute ?? 0)) - Double(firstHour * 60)
                    if minute >= 0 && minute < Double((lastHour - firstHour) * 60) {
                        Rectangle().fill(Brand.accent).frame(width: width, height: 1.5)
                            .overlay(alignment: .leading) { Circle().fill(Brand.accent).frame(width: 6, height: 6) }
                            .offset(y: minute * hourHeight / 60).allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
            }
        }.frame(width: width, height: CGFloat(lastHour - firstHour) * hourHeight)
            .overlay(alignment: .leading) { Rectangle().fill(Brand.line).frame(width: 0.7).allowsHitTesting(false) }
            .dropDestination(for:String.self){items,point in
                guard canCreate,let key=items.first,let event=events.first(where:{$0.id==key}),!key.hasPrefix("visit-") else{return false}
                let minute=max(0,min(1425,firstHour*60+Int((point.y/hourHeight*60/15).rounded())*15))
                guard let target=RomeDate.calendar.date(bySettingHour:minute/60,minute:minute%60,second:0,of:day) else{return false}
                move(event,target);return true
            }
    }
    private func appointment(_ block: CalendarBlock, width: CGFloat) -> some View {
        let slot = width / CGFloat(block.columns)
        let eventWidth = max(1, slot - 2)
        let eventHeight = max(18, block.duration * hourHeight / 60 - 2)
        let showsDetails = eventWidth >= 80 && eventHeight > 65
        let titleLines = max(1,Int((eventHeight - (showsDetails ? 40:8))/18))
        let hex = block.event.person.isEmpty || !block.event.special.isEmpty ? settings.special : block.event.person == "Ale" ? settings.ale : block.event.person == "Mattia" ? settings.mattia : settings.fabiColor
        return Button { open(block.event) } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(block.event.title).font(.system(size: eventHeight < 24 ? 11 : eventWidth < 70 ? 12 : 14, weight: .semibold)).lineLimit(titleLines)
                    .fixedSize(horizontal: false, vertical: true)
                if showsDetails {
                    Text(block.event.starts, format: .dateTime.hour().minute()).font(.system(size: 11))
                    Text(Person.label(block.event.person)).font(.system(size: 11))
                }
            }.padding(.horizontal, eventWidth < 35 ? 2 : 4).padding(.vertical, eventHeight < 24 ? 1:4)
                .frame(width: eventWidth, height: eventHeight, alignment: .topLeading).clipped()
                .foregroundStyle(CalendarEventContrast.color(hex))
                .background(Color(hex: hex), in: RoundedRectangle(cornerRadius: 4))
        }.buttonStyle(.plain).draggable(block.event.id).offset(x: CGFloat(block.column) * slot + 1, y: block.topMinutes * hourHeight / 60)
            .accessibilityLabel(block.event.title + ", " + Person.label(block.event.person) + ", " + block.event.starts.formatted(date: .abbreviated, time: .shortened))
    }
}

private enum CalendarEventContrast {
    static func color(_ hex: String) -> Color {
        let value = UInt64(hex, radix: 16) ?? 0
        let light = Double((value >> 16) & 255) * 0.299 + Double((value >> 8) & 255) * 0.587 + Double(value & 255) * 0.114
        return light > 160 ? .black : .white
    }
}
