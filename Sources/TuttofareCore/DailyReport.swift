import Foundation

public enum DailyOutcome: String, Codable, CaseIterable, Sendable {
    case done, continuing = "continue", notDone = "not_done"
    public var label:String {switch self {case .done:"Fatto";case .continuing:"Da continuare";case .notDone:"Non eseguito"}}
    public var symbol:String {switch self {case .done:"checkmark.circle.fill";case .continuing:"arrow.right.circle.fill";case .notDone:"minus.circle.fill"}}
}
public struct DailyReportEntry: Codable, Identifiable, Sendable, Equatable {
    public var day,person,event_key,title,detail,kind,starts,ends:String
    public var practice,report_id,outcome,updated:String?
    public var notes:String
    public var version:Int
    public var all_day,editable,source_changed:Bool
    public var id:String {person+":"+day+":"+event_key}
    public var status:DailyOutcome? {outcome.flatMap(DailyOutcome.init(rawValue:))}
    public var timeLabel:String {
        if all_day{return "Tutta la giornata"}
        guard let start=RomeDate.parse(starts),let end=RomeDate.parse(ends) else{return ""}
        let lower=RomeDate.parse(day+"T00:00:00") ?? start
        // Use the selected civil day for multi-day appointments.
        let f=DateFormatter();f.locale=Locale(identifier:"it_IT");f.timeZone=TimeZone(identifier:"Europe/Rome");f.dateFormat="HH:mm"
        let endDay=PersonalAgenda.day(end)
        return (PersonalAgenda.day(start)<day ? "00:00":f.string(from:start))+" – "+(endDay>day ? "24:00":f.string(from:max(lower,end)))
    }
    public static func preview(events:[AgendaEvent],day:String,person:String?,actor:String)->[Self] {
        events.filter { e in
            Agenda.matches(e,scope:"Clienti") && !e.person.isEmpty && (person==nil || e.person==person)
            && PersonalAgenda.day(e.starts)<=day && PersonalAgenda.day(e.ends.addingTimeInterval(-0.001))>=day
        }.map { e in
            Self(day:day,person:e.person,event_key:e.id,title:e.title,detail:e.detail,kind:e.kind,starts:RomeDate.string(e.starts),ends:RomeDate.string(e.ends),practice:e.practiceID,notes:"",version:0,all_day:e.allDay,editable:e.person==actor,source_changed:false)
        }
    }
}
