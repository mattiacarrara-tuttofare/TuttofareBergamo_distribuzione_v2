import Foundation

public struct AutoTurnGrant:Codable,Sendable {
    public var token:String
    public var expires_at:String
    public var days:[Int]
    public var user_id:String
    public var paused:String?
}
public enum ShiftSchedule {
    public static var calendar:Calendar {var c=Calendar(identifier:.gregorian);c.timeZone=TimeZone(identifier:"Europe/Rome")!;return c}
    public static func day(_ date:Date)->String {let c=calendar.dateComponents([.year,.month,.day],from:date);return String(format:"%04d-%02d-%02d",c.year!,c.month!,c.day!)}
    public static func allowed(_ grant:AutoTurnGrant,at now:Date=Date())->Bool {
        let c=calendar,weekday=(c.component(.weekday,from:now)+5)%7+1,hour=c.component(.hour,from:now)
        return weekday<=5 && grant.days.contains(weekday) && grant.paused != day(now) && hour>=8 && hour<18 && (RomeDate.parse(grant.expires_at) ?? .distantPast)>now
    }
    public static func nextStart(_ grant:AutoTurnGrant,after now:Date=Date())->Date? {
        let c=calendar
        for offset in 0...7 {
            guard let d=c.date(byAdding:.day,value:offset,to:now),let start=c.date(bySettingHour:8,minute:0,second:0,of:d) else{continue}
            if start>now && allowed(grant,at:start){return start}
        };return nil
    }
}
