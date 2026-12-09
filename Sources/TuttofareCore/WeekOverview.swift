import Foundation

public struct WeekDaySummary: Identifiable, Sendable {
    public var id: Date { day }
    public var day: Date
    public var events: [AgendaEvent]
    public var count: Int { events.count }
    public var mattia: Int { events.filter { $0.special.isEmpty && $0.person == "Mattia" }.count }
    public var ale: Int { events.filter { $0.special.isEmpty && $0.person == "Ale" }.count }
    public var office: Int { events.filter { $0.special.isEmpty && $0.person != "Mattia" && $0.person != "Ale" }.count }
    public var special: Int { events.filter { !$0.special.isEmpty }.count }
}

/// Seven days are always represented. Counts use only the already-authorized, filtered events.
public struct WeekOverview: Sendable {
    public let days: [WeekDaySummary]
    public let total: Int
    public var busyDays: Int { days.filter { $0.count > 0 }.count }
    public var maximum: Int { max(1, days.map(\.count).max() ?? 0) }
    public init(events: [AgendaEvent], containing date: Date) {
        let calendar = RomeDate.calendar
        let start = calendar.dateInterval(of: .weekOfYear, for: date)!.start
        let end = calendar.date(byAdding: .day, value: 7, to: start)!
        let visible = events.filter { $0.starts < end && $0.ends > start && $0.ends > $0.starts }
        total = Set(visible.map(\.id)).count
        days = (0..<7).map { offset in
            let day = calendar.date(byAdding: .day, value: offset, to: start)!
            let next = calendar.date(byAdding: .day, value: 1, to: day)!
            var ids = Set<String>()
            return WeekDaySummary(day: day, events: visible.filter { $0.starts < next && $0.ends > day && ids.insert($0.id).inserted })
        }
    }
}
