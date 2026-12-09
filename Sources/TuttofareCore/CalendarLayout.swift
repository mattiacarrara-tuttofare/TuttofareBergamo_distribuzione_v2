import Foundation

public struct CalendarBlock:Identifiable,Sendable {
    public var id:String {event.id}
    public let event:AgendaEvent
    public let topMinutes:Double
    public let duration:Double
    public let column:Int
    public var columns:Int
}
public enum CalendarLayout {
    public static func blocks(_ events:[AgendaEvent],day:Date,startHour:Int,endHour:Int)->[CalendarBlock] {
        let cal=RomeDate.calendar,start=cal.startOfDay(for:day),next=cal.date(byAdding:.day,value:1,to:start)!
        func position(_ date:Date)->Double {
            if date<=start{return 0};if date>=next{return 1440}
            let c=cal.dateComponents([.hour,.minute,.second],from:date);return Double((c.hour ?? 0)*60+(c.minute ?? 0))+Double(c.second ?? 0)/60
        }
        let candidates=events.filter{!$0.allDay && $0.starts<next && $0.ends>start}.sorted{$0.starts==$1.starts ? $0.ends>$1.ends:$0.starts<$1.starts}
        var output:[CalendarBlock]=[],group:[CalendarBlock]=[],ends:[Double]=[],groupEnd:Double=0
        func flush(){let count=max(1,ends.count);output += group.map{var item=$0;item.columns=count;return item};group=[];ends=[]}
        for event in candidates {
            let rawTop=position(event.starts),rawEnd=position(event.ends)
            // During the repeated autumn hour the clock may move backwards.
            // Keep a positive-duration appointment visible on the civil-time grid.
            let visibleEnd=rawEnd<=rawTop && event.ends>event.starts ? rawTop+min(60,event.ends.timeIntervalSince(event.starts)/60):rawEnd
            let top=max(Double(startHour*60),rawTop),end=min(Double(endHour*60),visibleEnd)
            guard end>top else {continue}
            if !group.isEmpty && top>=groupEnd {flush()}
            let index=ends.firstIndex(where:{$0<=top}) ?? ends.count
            if index==ends.count {ends.append(end)}else{ends[index]=end}
            groupEnd=max(group.isEmpty ? 0:groupEnd,end)
            group.append(CalendarBlock(event:event,topMinutes:top-Double(startHour*60),duration:end-top,column:index,columns:1))
        }
        flush();return output
    }
}
