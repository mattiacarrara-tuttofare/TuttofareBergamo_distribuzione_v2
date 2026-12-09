import Foundation

public struct PlannedNotice:Identifiable,Sendable {
    public var id:String
    public var due:Date
    public var link:String
    public var kind:String
}
public enum NotificationPlan {
    /// Generic notification content avoids exposing customers or confidential calendar titles on the lock screen.
    public static func make(_ workspace:Workspace,now:Date=Date(),limit:Int=60)->[PlannedNotice] {
        var result:[PlannedNotice]=[]
        let name=workspace.actor.name
        var calendar=Calendar(identifier:.gregorian);calendar.timeZone=TimeZone(identifier:"Europe/Rome")!
        for p in workspace.practices where ["organize","scheduled","working"].contains(p.status) {
            guard let plan=p.material_plan,plan.enabled else{continue}
            for day in plan.dates where !(plan.checks[day]?.ready ?? false) {
                guard let target=RomeDate.parse(day+"T12:00:00+01:00"),let previous=calendar.date(byAdding:.day,value:-1,to:target) else{continue}
                let slots=name==plan.recipient ? [0,1,2,3]:name=="Mattia" ? [3]:[]
                for slot in slots {
                    guard let due=calendar.date(bySettingHour:18+slot/2,minute:slot%2*30,second:0,of:previous),due>now else{continue}
                    result.append(.init(id:"material-"+p.id+"-"+day+"-"+String(slot),due:due,link:"practice:"+p.id,kind:name==plan.recipient ? "Materiale per domani: verifica la conferma":"Controlla la conferma del materiale"))
                }
            }
        }
        for t in workspace.todos ?? [] where t.done_at == nil {
            if let due=RomeDate.parse(t.remind_at),due>now {result.append(.init(id:"todo-"+t.id+"-"+String(t.version),due:due,link:"todo:"+t.id,kind:"Una tua cosa da fare"))}
        }
        for r in workspace.reminders where r.recipient==name && r.status=="open" {
            guard let due=RomeDate.parse(r.snoozed_until) ?? RomeDate.parse(r.due_at)?.addingTimeInterval(-Double((r.lead_minutes ?? 15)*60)),due>now else{continue}
            result.append(.init(id:"reminder-"+r.id+"-"+String(r.version),due:due,link:"reminder:"+r.id,kind:"Promemoria"))
        }
        for t in workspace.tasks where t.assignee==name && t.done==0 && t.cancelled==0 && ["ready","blocked","planned"].contains(t.state) {
            guard let due=RomeDate.parse(t.due),due>now else{continue}
            result.append(.init(id:"task-"+t.id+"-"+(t.due ?? ""),due:due,link:"task:"+t.id,kind:"Compito da ricordare"))
        }
        for e in Agenda.events(in:workspace) where e.person==name && !e.id.hasPrefix("quick-") {
            if e.id.hasPrefix("visit-"){continue}
            if let id=e.practiceID,let p=workspace.practices.first(where:{$0.id==id}),["closed","rejected"].contains(p.status) || (e.id.hasPrefix("survey-") && p.survey_completed_at != nil){continue}
            let due=e.starts.addingTimeInterval(-15*60);guard due>now else{continue}
            result.append(.init(id:"event-"+e.id+"-"+RomeDate.string(e.starts),due:due,link:e.practiceID.map{"practice:"+$0} ?? "agenda",kind:"Appuntamento tra 15 minuti"))
        }
        return Array(result.sorted{$0.due==$1.due ? $0.id<$1.id:$0.due<$1.due}.prefix(max(0,limit)))
    }
}
