import Foundation

public enum TodoSection:String,CaseIterable,Identifiable,Sendable {
    case overdue,today,upcoming,undated,completed
    public var id:String {rawValue}
    public var title:String {switch self {case .overdue:"Scadute";case .today:"Oggi";case .upcoming:"Prossimi giorni";case .undated:"Senza scadenza";case .completed:"Completate"}}
    public var symbol:String {switch self {case .overdue:"exclamationmark.circle";case .today:"sun.max";case .upcoming:"calendar";case .undated:"tray";case .completed:"checkmark.circle"}}
}
public enum PersonalAgenda {
    public static func day(_ date:Date)->String {let f=DateFormatter();f.locale=Locale(identifier:"en_US_POSIX");f.timeZone=TimeZone(identifier:"Europe/Rome");f.dateFormat="yyyy-MM-dd";return f.string(from:date)}
    public static func date(_ todo:PersonalTodo)->String? {todo.due_on ?? RomeDate.parse(todo.remind_at).map{day($0)}}
    public static func section(_ todo:PersonalTodo,now:Date=Date())->TodoSection {
        if todo.done_at != nil{return .completed}
        guard let due=date(todo) else{return .undated}
        return due<day(now) ? .overdue:due==day(now) ? .today:.upcoming
    }
    public static func ordered(_ todos:[PersonalTodo])->[PersonalTodo] {todos.sorted {a,b in
        if a.done_at != nil && b.done_at != nil{return (a.done_at ?? "") > (b.done_at ?? "")}
        let ad=date(a) ?? "9999",bd=date(b) ?? "9999"
        if ad != bd{return ad<bd}
        let ar=a.remind_at ?? "9999",br=b.remind_at ?? "9999"
        if ar != br{return ar<br}
        return a.created==b.created ? a.id<b.id:a.created>b.created
    }}
}
