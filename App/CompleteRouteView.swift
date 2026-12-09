import SwiftUI
import TuttofareCore

enum JourneyPeople {
    static func color(_ name:String)->Color {Color(hex:name=="Ale" ? "D7A623":name=="Fabiana" ? "7951B0":"C80E29")}
    static func ink(_ name:String)->Color {Color(hex:name=="Ale" ? "765308":name=="Fabiana" ? "69409C":"AA1026")}
}
struct JourneyPersonBadge:View {
    let person:String
    var body:some View {HStack(spacing:4){Circle().fill(JourneyPeople.color(person)).frame(width:5,height:5);Text(Person.label(person)).font(.system(size:11,weight:.semibold))}.foregroundStyle(JourneyPeople.ink(person)).padding(.horizontal,7).padding(.vertical,4).background(JourneyPeople.color(person).opacity(0.10),in:RoundedRectangle(cornerRadius:7)).fixedSize()}
}
struct JourneyLegend:View {
    var body:some View {HStack(spacing:7){ForEach(["Mattia","Ale","Fabiana"],id:\.self){JourneyPersonBadge(person:$0)};Spacer(minLength:0)}.accessibilityElement(children:.ignore).accessibilityLabel("Legenda: Mattia rosso, Ale giallo, Fabi viola")}
}
struct CompletePracticeRoute:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    let phase:Int
    private var tasks:[WorkTask] {PracticeJourney.route(store.workspace.tasks.filter{$0.practice==practice.id && PracticeJourney.phase($0)==phase})}
    var body:some View {VStack(alignment:.leading,spacing:14){
        JourneyLegend()
        HStack{Text(["Richiesta e sopralluogo","Preventivo e risposta","Preparazione e intervento","Controllo finale e saldo"][phase]).font(BrandFont.headline);Spacer(minLength:4);Text("\(tasks.filter{$0.done==1}.count)/\(tasks.count)").font(BrandFont.caption).foregroundStyle(.secondary)}
        if !tasks.isEmpty {ProgressView(value:Double(tasks.filter{$0.done==1}.count),total:Double(tasks.count)).tint(Brand.accent);CompleteRouteList(practice:practice,tasks:tasks)}
        else {Text("Nessun controllo presente in questa fase.").font(BrandFont.subheadline).foregroundStyle(.secondary)}
    }}
}
struct CompleteRouteList:View {
    let practice:Practice
    let tasks:[WorkTask]
    var body:some View {VStack(spacing:0){ForEach(Array(PracticeJourney.route(tasks).enumerated()),id:\.element.id){i,task in
        JourneyTaskRow(practice:practice,task:task)
        if i<tasks.count-1 {Divider()}
    }}.background(Brand.surface,in:RoundedRectangle(cornerRadius:21)).clipShape(RoundedRectangle(cornerRadius:21)).overlay(RoundedRectangle(cornerRadius:21).stroke(Brand.line,lineWidth:0.7))}
}
struct JourneyTaskRow:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    let task:WorkTask
    @State private var action:WorkflowIntent?
    @State private var upload=false
    @State private var parties=false
    @State private var scope=false
    @State private var technical=false
    @State private var response=false
    @State private var visit=false
    private var manageable:Bool {store.isCloud && ChecklistPlan.canManage(task,as:store.person)}
    private var missing:String? {ChecklistPlan.missingRequirement(task,in:store.workspace)}
    private var quick:Bool {ChecklistPlan.canCompleteNow(task,as:store.person) && missing==nil}
    private var material:WorkTask? {store.workspace.tasks.first{$0.practice==practice.id && $0.workflow_key=="material_ready" && $0.cancelled==0}}
    private var handoff:Bool {task.workflow_key=="schedule" && task.done==0 && material?.done==1}
    private var isFile:Bool {["quote_file","signed_quote","conformity"].contains(task.workflow_key ?? "")}
    private var technicalAnchor:Bool {task.workflow_key=="feasibility" || (task.workflow_key ?? "").hasPrefix("trade_")}
    private var actionLabel:String? {
        guard manageable,task.done==0 else{return nil}
        if isFile,missing != nil{return "PDF"}
        if ["scope_confirm","work_checklist"].contains(task.workflow_key ?? ""){return "Elenco"}
        if technicalAnchor{return "Verifica"}
        guard task.state=="ready",!quick else{return nil}
        return ["schedule":"Data","run_work":"Rapporto","owner_approval":"Approva","owner_check":"Verifica","quote_send":"Invio","close_review":"Chiudi","survey":"Apri"][task.workflow_key ?? ""] ?? "Apri"
    }
    private var detail:String {
        if task.done==1 {return PracticeJourney.confirmation(task)}
        if !task.blocked_reason.isEmpty {return task.blocked_reason}
        if handoff,let material {return material.confirmed_by.map{Person.label($0)+" ha confermato il materiale"} ?? "Materiale pronto · controllo di "+Person.label(material.assignee)}
        if let wait=task.waits.first{return "Prima: "+Person.label(wait.assignee)+" · "+wait.title}
        if let missing{return missing}
        if task.workflow_key=="schedule",let material,material.done==0{return "Materiale da confermare · "+Person.label(material.assignee)}
        if task.state=="planned" {return "Promemoria programmato"}
        return task.state=="ready" ? "Da fare":"In attesa"
    }
    var body:some View {
        HStack(alignment:.center,spacing:2){
            if manageable,task.done==0,quick,!technicalAnchor {
                Button {Task{await store.completeQuickTask(task)}} label:{Group{if store.savingTaskID==task.id{ProgressView()}else{Image(systemName:"circle").font(.system(size:24))}}.frame(width:44,height:44)}.buttonStyle(.plain).foregroundStyle(Brand.accent).disabled(store.checklistSaving).accessibilityLabel("Segna eseguito: "+PracticeJourney.routeTitle(task))
            }else{Image(systemName:task.done==1 ? "checkmark.circle":task.state=="waiting" || task.state=="planned" ? "clock":task.workflow_key=="schedule" ? "calendar":"circle").font(.system(size:23)).foregroundStyle(task.done==1 ? Color.secondary:Brand.accent).frame(width:44,height:44)}
            VStack(alignment:.leading,spacing:5){
                HStack(alignment:.top,spacing:5){NavigationLink{TaskDetailView(id:task.id)}label:{Text(PracticeJourney.routeTitle(task)).font(.system(size:13,weight:task.done==1 ? .medium:.semibold)).foregroundStyle(Brand.ink).fixedSize(horizontal:false,vertical:true).frame(maxWidth:.infinity,alignment:.leading)}.buttonStyle(.plain).accessibilityLabel("Dettagli: "+task.title);JourneyPersonBadge(person:task.assignee)}
                HStack(alignment:.center,spacing:7){VStack(alignment:.leading,spacing:3){Text(detail).font(.system(size:11)).foregroundStyle(handoff ? JourneyPeople.ink(task.assignee):Color.secondary).fixedSize(horizontal:false,vertical:true);if task.done==1,let date=RomeDate.parse(task.confirmed_at){Text(date,format:.dateTime.day().month(.abbreviated).hour().minute()).font(.system(size:11)).foregroundStyle(.secondary)};if let failure=store.checklistFailures[task.id]{Text(failure).font(BrandFont.caption).foregroundStyle(Brand.accent)}}.frame(maxWidth:.infinity,alignment:.leading)
                    if let actionLabel{Button(actionLabel){act()}.font(.system(size:11,weight:.semibold)).padding(.horizontal,10).frame(minHeight:44).background(handoff ? JourneyPeople.color(task.assignee):Brand.muted,in:RoundedRectangle(cornerRadius:10)).foregroundStyle(handoff ? Color.white:Brand.ink).buttonStyle(.plain).disabled(store.checklistSaving)}
                }
            }
        }.padding(.leading,4).padding(.trailing,11).padding(.vertical,9).frame(minHeight:65).background(handoff ? JourneyPeople.color(task.assignee).opacity(0.07):task.done==1 ? Brand.muted.opacity(0.28):Brand.surface)
        .sheet(item:$action){WorkflowSheet(practice:practice,intent:$0,task:task)}
        .sheet(isPresented:$upload){FileUploadView(practice:practice,task:task)}
        .sheet(isPresented:$parties){PracticePartiesEditor(practice:practice)}
        .sheet(isPresented:$technical){TechnicalReviewEditor(practice:practice,task:task)}
        .sheet(isPresented:$scope){NavigationStack{ScrollView{WorkScopeView(practice:practice).padding(20)}.navigationTitle("Elenco dei lavori").toolbar{ToolbarItem(placement:.cancellationAction){Button("Chiudi"){scope=false}}}}}
        .visitPresentation(isPresented:$visit){ClientVisitView(id:practice.id)}
    }
    private func act(){
        if isFile,missing != nil {upload=true;return}
        if ["scope_confirm","work_checklist"].contains(task.workflow_key ?? ""){scope=true;return}
        if technicalAnchor{technical=true;return}
        switch task.workflow_key ?? "" {
        case "owner_check":parties=true
        case "survey":visit=true
        case "schedule":action = .schedule_work
        case "quote_send":action = .quote_sent
        case "owner_approval":action = .complete_task
        case "run_work":action = .report
        case "close_review":action = .close
        default:action = .complete_task
        }
    }
}
