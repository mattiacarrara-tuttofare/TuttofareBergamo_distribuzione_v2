import SwiftUI
import TuttofareCore

struct WeekOverviewCard: View {
    let overview: WeekOverview
    let selected: Date
    let settings: CalendarPreferences
    let select: (Date) -> Void
    private let names = ["LUN", "MAR", "MER", "GIO", "VEN", "SAB", "DOM"]
    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("LA SETTIMANA A COLPO D’OCCHIO").font(BrandFont.caption2.weight(.bold)).tracking(1.2).foregroundStyle(.white.opacity(0.8))
                    Text(rangeTitle).font(BrandFont.title2.bold()).foregroundStyle(.white)
                    Text(overview.busyDays == 1 ? "1 giorno con impegni" : "\(overview.busyDays) giorni con impegni").font(BrandFont.caption).foregroundStyle(.white.opacity(0.85))
                }
                Spacer(minLength: 0)
                VStack(spacing: 1) {
                    Text("\(overview.total)").font(.system(size: 42, weight: .bold, design: .rounded)).monospacedDigit()
                    Text(overview.total == 1 ? "appuntamento" : "appuntamenti").font(BrandFont.caption2.weight(.medium))
                }.foregroundStyle(.white).padding(.horizontal, 13).padding(.vertical, 10)
                    .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 18))
            }.padding(20).frame(maxWidth: .infinity, alignment: .leading).background(BrandFeatureBackground())
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 4) {
                    ForEach(Array(overview.days.enumerated()), id: \.element.id) { index, item in
                        dayButton(item, index: index)
                    }
                }
                HStack(spacing: 6) {
                    Image(systemName: "hand.tap").foregroundStyle(Brand.accent)
                    Text("Tocca un giorno per vedere gli appuntamenti.")
                }.font(BrandFont.caption2).foregroundStyle(.secondary)
                ViewThatFits(in:.horizontal) {
                    HStack(spacing:12) { legend("Mattia",settings.mattia);legend("Ale",settings.ale);legend("Fabi",settings.fabiColor);legend("Particolare",settings.special) }
                    VStack(alignment:.leading,spacing:8) {HStack(spacing:12){legend("Mattia",settings.mattia);legend("Ale",settings.ale)};HStack(spacing:12){legend("Fabi",settings.fabiColor);legend("Particolare",settings.special)}}
                }
            }.padding(12).padding(.top, 4).background(Brand.surface)
        }.clipShape(RoundedRectangle(cornerRadius:BrandRadius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius:BrandRadius.card).stroke(Brand.line.opacity(0.7)))
            .shadow(color: Brand.red.opacity(0.09), radius: 18, x: 0, y: 7)
    }
    private var rangeTitle: String {
        guard let first = overview.days.first?.day, let last = overview.days.last?.day else { return "La settimana" }
        let f = DateFormatter(); f.locale = Locale(identifier: "it_IT"); f.timeZone = RomeDate.calendar.timeZone
        f.dateFormat = RomeDate.calendar.isDate(first, equalTo: last, toGranularity: .month) ? "d" : "d MMM"
        let start = f.string(from: first); f.dateFormat = "d MMM"
        return start + " – " + f.string(from: last)
    }
    private func dayButton(_ day: WeekDaySummary, index: Int) -> some View {
        let active = RomeDate.calendar.isDate(day.day, inSameDayAs: selected)
        let today = RomeDate.calendar.isDateInToday(day.day)
        return Button { select(day.day) } label: {
            VStack(spacing: 7) {
                Text(names[index]).font(.system(size: 10, weight: .bold)).foregroundStyle(active ? Brand.accent : .secondary)
                Text(day.day, format: .dateTime.day()).font(.system(size: 19, weight: .bold, design: .rounded))
                    .foregroundStyle(active ? Brand.accent : Brand.ink)
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 5).fill(Brand.muted).frame(width: 18, height: 52)
                    if day.count > 0 {
                        VStack(spacing: 0) {
                            segment(day.special, settings.special)
                            segment(day.office, settings.fabiColor)
                            segment(day.ale, settings.ale)
                            segment(day.mattia, settings.mattia)
                        }.frame(width: 18).clipShape(RoundedRectangle(cornerRadius: 5))
                    }
                }.accessibilityHidden(true)
                Text("\(day.count)").font(.system(size: 16, weight: .bold, design: .rounded)).foregroundStyle(active ? Brand.accent : Brand.ink).monospacedDigit()
                Circle().fill(today ? Brand.accent : .clear).frame(width: 4, height: 4)
            }.padding(.vertical, 10).frame(maxWidth: .infinity)
                .background(active ? Brand.tint : .clear, in: RoundedRectangle(cornerRadius: 15))
                .overlay(RoundedRectangle(cornerRadius: 15).stroke(active ? Brand.accent.opacity(0.35) : .clear, lineWidth: 1))
                .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(day.day.formatted(.dateTime.weekday(.wide).day().month()) + ", \(day.count) " + (day.count == 1 ? "appuntamento" : "appuntamenti"))
            .accessibilityAddTraits(active ? .isSelected : [])
    }
    @ViewBuilder private func segment(_ count: Int, _ hex: String) -> some View {
        if count > 0 { Color(hex: hex).frame(height: 52 * CGFloat(count) / CGFloat(overview.maximum)) }
    }
    private func legend(_ title:String,_ hex:String)->some View {HStack(spacing:4){Circle().fill(Color(hex:hex)).frame(width:6,height:6);Text(title).font(BrandFont.caption2).foregroundStyle(.secondary)}}
}
