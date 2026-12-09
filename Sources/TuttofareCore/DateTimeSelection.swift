import Foundation

public enum DateTimeSelection {
    /// Reject nonexistent Italian local times rather than silently changing them.
    public static func date(day:Date,hour:Int,minute:Int)->Date? {
        guard (0...23).contains(hour),(0...59).contains(minute) else{return nil}
        let calendar=RomeDate.calendar
        var parts=calendar.dateComponents([.year,.month,.day],from:day)
        parts.hour=hour;parts.minute=minute;parts.second=0
        guard let value=calendar.date(from:parts) else{return nil}
        let check=calendar.dateComponents([.year,.month,.day,.hour,.minute],from:value)
        guard check.year==parts.year,check.month==parts.month,check.day==parts.day,check.hour==hour,check.minute==minute else{return nil}
        return value
    }
}
