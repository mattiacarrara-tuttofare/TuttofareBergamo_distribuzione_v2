import Foundation

public struct SearchHit: Identifiable, Sendable {
    public enum Kind: String, Sendable { case practice, task, calendar, reminder, file }
    public var id: String
    public var kind: Kind
    public var target: String
    public var title: String
    public var detail: String
    public var practice: String?
}

public enum WorkspaceSearch {
    /// Searches only the snapshot authorized by the server; never merges accounts or caches.
    public static func find(_ query: String, in w: Workspace) -> [SearchHit] {
        let q = normalize(query).trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else { return [] }
        let words = q.split(whereSeparator: \.isWhitespace).map(String.init)
        let phone = q.filter(\.isNumber)
        func matches(_ text: String, telephone: String = "") -> Bool {
            let text = normalize(text)
            return words.allSatisfy { text.contains($0) } || (phone.count >= 5 && q.allSatisfy { $0.isNumber || "+ ()-.".contains($0) } && telephone.filter(\.isNumber).contains(phone))
        }
        func client(_ id: String?) -> String { w.practices.first { $0.id == id }?.client ?? "" }
        var hits: [SearchHit] = []
        for p in w.practices where matches([p.client,p.title,p.phone,p.address,p.survey_notes,p.booking_notes].joined(separator: " "), telephone: p.phone) {
            hits.append(.init(id:"practice-"+p.id,kind:.practice,target:p.id,title:p.client,detail:p.title+" · "+p.address,practice:p.id))
        }
        for t in w.tasks where t.cancelled == 0 && matches(t.title+" "+client(t.practice)+" "+t.result+" "+t.assignee+" "+w.messages.filter{$0.task==t.id}.map(\.text).joined(separator:" ")) {
            hits.append(.init(id:"task-"+t.id,kind:.task,target:t.id,title:t.actionTitle,detail:client(t.practice)+" · "+t.assignee+" · "+t.stateLabel,practice:t.practice))
        }
        for e in w.calendar where matches(e.title+" "+e.notes+" "+e.assignee) {
            hits.append(.init(id:"calendar-"+e.id,kind:.calendar,target:e.id,title:e.title,detail:e.assignee+" · "+CalendarAccess.label(e.scope),practice:nil))
        }
        for r in w.reminders where matches(r.title+" "+r.notes+" "+r.recipient+" "+client(r.practice)) {
            hits.append(.init(id:"reminder-"+r.id,kind:.reminder,target:r.id,title:r.title,detail:r.recipient+" · "+client(r.practice),practice:r.practice))
        }
        for f in w.documents where matches(f.filename+" "+client(f.practice)) {
            hits.append(.init(id:"file-"+f.id,kind:.file,target:f.id,title:f.filename,detail:client(f.practice),practice:f.practice))
        }
        for f in w.photos where matches(f.filename+" "+client(f.practice)) {
            hits.append(.init(id:"file-"+f.id,kind:.file,target:f.id,title:f.filename,detail:client(f.practice),practice:f.practice))
        }
        return Array(hits.prefix(60))
    }
    private static func normalize(_ s: String) -> String { s.folding(options:[.caseInsensitive,.diacriticInsensitive],locale:Locale(identifier:"it_IT")) }
}

public struct JourneyStage: Identifiable, Sendable {
    public var id: Int
    public var title: String
    public var person: String
    public var symbol: String
    public var state: String
}
public enum PracticeJourney {
    public static func stages(_ p: Practice, tasks: [WorkTask]) -> [JourneyStage] {
        let direct = p.intake_type == "confirmed"
        let titles = direct ? ["Preparazione","Intervento","Documenti e saldo"] : ["Sopralluogo","Verifiche","Preventivo","Preparazione","Intervento","Documenti e saldo"]
        let symbols = direct ? ["shippingbox","wrench.and.screwdriver","checkmark.seal"] : ["camera","checklist","doc.text","shippingbox","wrench.and.screwdriver","checkmark.seal"]
        let people = direct ? ["Fabi e "+p.assigned_to,p.assigned_to,"Fabi"] : [p.surveyor,p.categories.contains("Elettrico") ? "Ale":"Mattia","Mattia e Fabi","Fabi e "+p.assigned_to,p.assigned_to,"Fabi"]
        var current: Int
        switch p.status {
        case "waiting","rejected": current = direct ? 0:2
        case "organize","scheduled": current = direct ? 0:3
        case "working": current = direct ? 1:4
        case "documents","closed": current = direct ? 2:5
        default: current = direct ? 0 : p.survey_completed_at == nil ? 0 : tasks.contains{$0.practice==p.id && $0.workflow_key=="quote_prepare" && $0.state=="ready"} ? 2:1
        }
        return titles.indices.map { i in .init(id:i,title:titles[i],person:people[i],symbol:symbols[i],state:p.status=="closed" || i<current ? "done" : p.status=="rejected" ? (i==current ? "stopped":"future") : i==current ? "current":"future") }
    }
}
