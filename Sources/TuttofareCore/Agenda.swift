import Foundation

public struct AgendaEvent: Identifiable, Sendable {
    public var id: String
    public var title: String
    public var detail: String
    public var person: String
    public var starts: Date
    public var ends: Date
    public var practiceID: String?
    public var special: String
    public var kind: String
    public var allDay:Bool = false
    public var scheduleLabel:String {CalendarPeriod(start:starts,minutes:Int(ends.timeIntervalSince(starts)/60),allDay:allDay).label}
    public var colorHex: String {
        if person.isEmpty || !special.isEmpty { return "827D77" }
        return person == "Ale" ? "E5B323" : person == "Mattia" ? "CF132B" : "7951B0"
    }
    public func overlaps(_ other: AgendaEvent) -> Bool {
        starts < other.ends && other.starts < ends
    }
}

public enum Agenda {
    public static func matches(_ event:AgendaEvent,scope:String)->Bool {
        if scope=="Tutti"{return true}
        if scope=="Clienti"{return ["Sopralluogo","Intervento","Impegni del team"].contains(event.kind)}
        if scope=="Impegni interni"{return ["Incarico","Urgenza","Ufficio","Tecnici"].contains(event.kind)}
        return event.kind==scope
    }
    /// Input must already be filtered by the server. This does not authorize access.
    public static func events(in workspace: Workspace, includeCompleted:Bool=false) -> [AgendaEvent] {
        var events: [AgendaEvent] = []
        for p in workspace.practices {
            if let date = RomeDate.parse(p.survey_at), p.survey_cancelled != true, p.intake_type != "confirmed", p.status != "rejected" {
                events.append(.init(id: "survey-" + p.id, title: p.surnameFirst, detail: p.title + " · " + p.address,
                                    person: p.surveyor, starts: date, ends: date.addingTimeInterval(Double(p.survey_minutes * 60)),
                                    practiceID: p.id, special: p.survey_special, kind: "Sopralluogo", allDay:p.survey_all_day==true))
            }
            if let date = RomeDate.parse(p.appointment), p.work_cancelled != true, p.status != "rejected" {
                events.append(.init(id: "work-" + p.id, title: p.surnameFirst, detail: p.title + " · " + p.address,
                                    person: p.assigned_to, starts: date, ends: date.addingTimeInterval(Double(p.work_minutes * 60)),
                                    practiceID: p.id, special: p.work_special, kind: "Intervento", allDay:p.work_all_day==true))
            }
        }
        for visit in workspace.visits ?? [] {
            guard let practice=workspace.practices.first(where:{$0.id==visit.practice}),let date=RomeDate.parse(visit.starts),RomeDate.parse(practice.appointment) != date else{continue}
            events.append(.init(id:"visit-"+visit.id,title:practice.client,detail:"Intervento precedente · "+practice.title,person:visit.person,starts:date,ends:date.addingTimeInterval(Double(visit.minutes*60)),practiceID:practice.id,special:"",kind:"Intervento"))
        }
        for item in workspace.calendar where includeCompleted || item.done == 0 {
            guard let date = RomeDate.parse(item.due) else { continue }
            events.append(.init(id: "calendar-" + item.id, title: (item.done == 1 ? "✓ ":"")+item.title, detail: item.notes, person: item.assignee,
                                starts: date, ends: date.addingTimeInterval(Double(item.duration_minutes * 60)), practiceID: nil,
                                special: item.special_notes, kind: CalendarAccess.label(item.scope), allDay:item.all_day==true))
        }
        return events.sorted { $0.starts < $1.starts }
    }
}
