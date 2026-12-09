import Foundation

/// Calendar-based directory over the server-authorized snapshot, never a new access rule.
public enum ClientAgenda {
    public static func date(_ p:Practice,in w:Workspace,now:Date=Date())->Date? {
        if let due=followupDate(p){return due}
        let today=RomeDate.calendar.startOfDay(for:now)
        var dates:[Date]=[]
        if PracticeGuide.needsSurvey(p),p.survey_cancelled != true,let d=RomeDate.parse(p.survey_at){dates.append(d)}
        if p.work_cancelled != true,let d=RomeDate.parse(p.appointment){dates.append(d)}
        dates += (w.visits ?? []).filter{$0.practice==p.id}.compactMap{RomeDate.parse($0.starts)}
        if let plan=p.material_plan,plan.enabled {dates += plan.dates.compactMap{workDay($0)}}
        if let next=dates.filter({$0>=today}).min(){return next}
        let due=w.tasks.filter{$0.practice==p.id && $0.done==0 && $0.cancelled==0 && ["ready","blocked"].contains($0.state)}.compactMap{RomeDate.parse($0.due)}
        return due.filter{$0>=today}.min() ?? due.min() ?? dates.max()
    }
    private static func workDay(_ value:String)->Date? {
        let parts=value.split(separator:"-").compactMap{Int($0)}
        guard parts.count==3 else{return nil}
        return RomeDate.calendar.date(from:DateComponents(year:parts[0],month:parts[1],day:parts[2],hour:8))
    }
    public static func phase(_ p:Practice)->Int {
        if ["documents","closed"].contains(p.status){return 3}
        if ["organize","scheduled","working"].contains(p.status){return 2}
        if PracticeGuide.needsSurvey(p){return 0}
        return 1
    }
    public static let phases=["Sopralluogo","Preventivo","Lavoro","Chiusura"]
    public static func group(_ p:Practice,in w:Workspace,now:Date=Date())->String {
        if p.directoryGroup=="Archivio"{return "Archivio"}
        if p.urgent == true{return "Urgenti"}
        if p.status=="working"{return "Lavori in corso"}
        guard let date=date(p,in:w,now:now) else{return "Da programmare"}
        let c=RomeDate.calendar,today=c.startOfDay(for:now)
        if date<today{return "Da riprendere"}
        if c.isDate(date,inSameDayAs:now){return "Oggi"}
        if let tomorrow=c.date(byAdding:.day,value:1,to:today),c.isDate(date,inSameDayAs:tomorrow){return "Domani"}
        if let week=c.dateInterval(of:.weekOfYear,for:now),week.contains(date){return "Questa settimana"}
        return "Più avanti"
    }
    public static let groups=["Urgenti","Lavori in corso","Oggi","Domani","Questa settimana","Da riprendere","Da programmare","Più avanti","Archivio"]
    public static func followupDate(_ p:Practice)->Date? {
        guard p.status=="waiting",p.decision=="pending" else{return nil}
        return RomeDate.parse(p.next_followup_at) ?? RomeDate.parse(p.quote_sent_at)?.addingTimeInterval(48*3600)
    }
    public static func quoteGroup(_ p:Practice,now:Date=Date())->String {
        if p.status=="waiting" {return followupDate(p).map{$0<=now}==true ? "Da sollecitare":"In attesa di risposta"}
        return PracticeGuide.needsSurvey(p) ? "Sopralluoghi":"Preventivi da preparare"
    }
    public static let quoteGroups=["Da sollecitare","In attesa di risposta","Preventivi da preparare","Sopralluoghi"]
    public static func find(in w:Workspace,query:String="",period:String="Settimana",stage:String="",now:Date=Date())->[Practice] {
        let words=query.split(whereSeparator:{$0.isWhitespace}).map(String.init)
        let week=RomeDate.calendar.dateInterval(of:.weekOfYear,for:now)!
        return w.practices.filter{p in
            if !stage.isEmpty && p.directoryGroup != stage{return false}
            if !words.isEmpty {return words.allSatisfy{(p.surnameFirst+" "+p.title+" "+p.address+" "+p.phone+" "+p.phone.filter{ $0.isNumber }).localizedStandardContains($0)}}
            if stage=="Preventivi" || stage=="Archivio"{return true}
            if period=="Archivio"{return p.directoryGroup=="Archivio"}
            guard p.directoryGroup != "Archivio" else{return false}
            if period=="Tutti aperti"{return true}
            return p.urgent==true || p.status=="working" || date(p,in:w,now:now).map{$0<week.end}==true
        }.sorted{a,b in
            if stage=="Preventivi" {
                let ag=quoteGroups.firstIndex(of:quoteGroup(a,now:now))!,bg=quoteGroups.firstIndex(of:quoteGroup(b,now:now))!
                if ag != bg{return ag<bg}
                if a.urgent != b.urgent{return a.urgent==true}
                let ad=followupDate(a) ?? date(a,in:w,now:now) ?? .distantFuture,bd=followupDate(b) ?? date(b,in:w,now:now) ?? .distantFuture
                if ad != bd{return ad<bd}
                return a.surnameFirst.localizedStandardCompare(b.surnameFirst) == .orderedAscending
            }
            let ag=groups.firstIndex(of:group(a,in:w,now:now))!,bg=groups.firstIndex(of:group(b,in:w,now:now))!
            if ag != bg{return ag<bg}
            let ad=date(a,in:w,now:now) ?? .distantFuture,bd=date(b,in:w,now:now) ?? .distantFuture
            if ad != bd{return ad<bd}
            return a.surnameFirst.localizedStandardCompare(b.surnameFirst) == .orderedAscending
        }
    }
}
