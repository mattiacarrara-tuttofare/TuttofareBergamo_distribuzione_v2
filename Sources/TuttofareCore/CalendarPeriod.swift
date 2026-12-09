import Foundation

public struct CalendarPeriod: Equatable, Sendable {
    public var start:Date
    /// For all-day entries this is the last included day, otherwise the end instant.
    public var end:Date
    public var allDay:Bool
    public init(start:Date=Date(),minutes:Int=60,allDay:Bool=false) {
        self.start=start;self.allDay=allDay
        self.end=start.addingTimeInterval(Double(minutes*60)-(allDay ? 1:0))
    }
    public var starts:Date {allDay ? RomeDate.calendar.startOfDay(for:start):start}
    public var ends:Date {allDay ? RomeDate.calendar.date(byAdding:.day,value:1,to:RomeDate.calendar.startOfDay(for:end))!:end}
    public var minutes:Int {Int(ends.timeIntervalSince(starts)/60)}
    public var valid:Bool {let duration=ends.timeIntervalSince(starts);return duration>=900 && duration<=31*86400 && Int(duration)%900==0}
    public var data:[String:String] {[
        "date":RomeDate.string(starts),"minutes":String(minutes),"all_day":allDay ? "true":"false",
        "end_day":allDay ? PersonalAgenda.day(end):"", "end_at":allDay ? "":RomeDate.string(ends)
    ]}
    public mutating func setAllDay(_ value:Bool) {
        if value && !allDay {end=end.addingTimeInterval(-1)}
        if !value && allDay {start=RomeDate.calendar.date(bySettingHour:8,minute:0,second:0,of:start)!;end=RomeDate.calendar.date(bySettingHour:18,minute:0,second:0,of:end)!}
        allDay=value
    }
    public mutating func moveStart(to date:Date) {
        if allDay {let days=RomeDate.calendar.dateComponents([.day],from:RomeDate.calendar.startOfDay(for:start),to:RomeDate.calendar.startOfDay(for:end)).day ?? 0;end=RomeDate.calendar.date(byAdding:.day,value:max(0,days),to:date)!}
        else {end=date.addingTimeInterval(max(900,end.timeIntervalSince(start)))}
        start=date
    }
    public var label:String {
        let f=DateFormatter();f.locale=Locale(identifier:"it_IT");f.timeZone=RomeDate.calendar.timeZone;f.dateFormat="d MMM"
        if allDay {return "Tutto il giorno"+(RomeDate.calendar.isDate(start,inSameDayAs:end) ? "":" · "+f.string(from:start)+" – "+f.string(from:end))}
        f.dateFormat="d MMM, HH:mm";return f.string(from:starts)+" – "+f.string(from:ends)
    }
}
