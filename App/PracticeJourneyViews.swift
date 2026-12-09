import SwiftUI
import TuttofareCore

struct PracticePhasePicker:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    @Binding var selected:Int?
    var body:some View {
        HStack(alignment:.top,spacing:5) {
            ForEach(Array(ClientAgenda.phases.enumerated()),id:\.offset){i,title in
                Button {selected=i} label:{VStack(spacing:7){
                    Text("\(i+1)").font(BrandFont.caption.bold()).frame(width:26,height:26).background(i==ClientAgenda.phase(practice) ? Brand.accent:Brand.muted,in:Circle()).foregroundStyle(i==ClientAgenda.phase(practice) ? Color.white:Brand.ink)
                    Text(title).font(.system(size:11,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                    let rows=PracticeJourney.visible(store.workspace.tasks.filter{$0.practice==practice.id && PracticeJourney.phase($0)==i})
                    let count=PracticeJourney.remaining(rows)
                    Text(count>0 ? "\(count) da fare":rows.isEmpty ? "—":"Fatto").font(.system(size:10)).foregroundStyle(.secondary)
                    Capsule().fill((selected ?? ClientAgenda.phase(practice))==i ? Brand.accent:Color.clear).frame(height:3)
                }.frame(maxWidth:.infinity).padding(.top,8)}.buttonStyle(.plain).accessibilityLabel(title+(i==ClientAgenda.phase(practice) ? ", fase attuale":""))
            }
        }.padding(.horizontal,16).background(Brand.surface)
    }
}

struct TechnicalReviewCard:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    let rows:[WorkTask]
    @State private var editing=false
    @State private var assignment=false
    @State private var needsCheck=false
    private var anchor:WorkTask? {rows.first{$0.done==0} ?? rows.first}
    var body:some View {
        if let anchor {
            VStack(alignment:.leading,spacing:12) {
                Label(rows.allSatisfy{$0.done==1} ? "Informazioni tecniche confermate":"Verifica tecnica",systemImage:rows.allSatisfy{$0.done==1} ? "checkmark.circle.fill":"wrench.and.screwdriver").font(BrandFont.headline)
                if rows.contains(where:{$0.done==0}) {
                    Text("Fattibilità, materiale e dubbi in un’unica verifica.").font(BrandFont.subheadline).foregroundStyle(.secondary)
                    if store.person == .mattia || store.person.rawValue==anchor.assignee {
                        Button("Ho tutto per il preventivo"){needsCheck=false;editing=true}.buttonStyle(PrimaryActionStyle()).disabled(!store.isCloud)
                        Button("Serve una verifica"){needsCheck=true;editing=true}.buttonStyle(SecondaryActionStyle()).disabled(!store.isCloud)
                        Button("Affida una verifica a un collega"){assignment=true}.font(BrandFont.subheadline).frame(minHeight:44).disabled(!store.isCloud)
                    }
                    ForEach(rows.filter{!$0.blocked_reason.isEmpty}){task in Label(task.blocked_reason,systemImage:"exclamationmark.circle").font(BrandFont.caption).foregroundStyle(Brand.accent)}
                    NavigationLink("Domande, risposte e offerte"){TaskDetailView(id:anchor.id)}.font(BrandFont.subheadline)
                }
            }
            .sheet(isPresented:$editing){TechnicalReviewEditor(practice:practice,task:anchor,needsCheck:needsCheck)}
            .sheet(isPresented:$assignment){ReminderEditor(kind:"quick",initialPractice:practice.id)}
        }
    }
}

struct TechnicalReviewEditor:View {
    @EnvironmentObject private var store:WorkspaceStore
    @Environment(\.dismiss) private var dismiss
    let practice:Practice
    let task:WorkTask
    @State private var confirmed=false
    @State private var supplier=false
    @State private var supplierConfirmed=false
    @State private var note=""
    @State private var waiting=false
    @State private var saving=false
    @State private var changeID=UUID().uuidString
    init(practice:Practice,task:WorkTask,needsCheck:Bool=false){self.practice=practice;self.task=task;_waiting=State(initialValue:needsCheck)}
    var body:some View {
        NavigationStack {
            Form {
                Section {Text(practice.surnameFirst).font(BrandFont.headline);Text("Conferma ciò che hai verificato. Le domande e le offerte restano collegate a questo cliente.")}
                Section {
                    Toggle("Manca ancora una verifica",isOn:$waiting)
                    if !waiting {
                        Toggle("Fattibilità e materiale necessario verificati",isOn:$confirmed)
                        Toggle("Serve un’offerta dal fornitore",isOn:$supplier)
                        if supplier {Toggle("Ho verificato offerta e disponibilità",isOn:$supplierConfirmed);LinkedFiles(context:AttachmentContext(practice:practice.id,task:task.id),title:practice.client,editable:true)}
                    }
                    TextField(waiting ? "Cosa manca?":"Nota facoltativa",text:$note,axis:.vertical).lineLimit(3...6)
                    if !task.blocked_reason.isEmpty {Text("Prima risolvi l’impedimento nelle domande e risposte.").foregroundStyle(Brand.accent)}
                }
            }.brandedForm().navigationTitle("Verifica tecnica")
            .toolbar{ToolbarItem(placement:.cancellationAction){Button("Chiudi"){dismiss()}.disabled(saving)}}
            .safeAreaInset(edge:.bottom){ActionFooter(title:waiting ? "Segna cosa manca":"Conferma informazioni",busy:saving,enabled:waiting ? !note.clean.isEmpty:confirmed && (!supplier || supplierConfirmed) && task.blocked_reason.isEmpty){Task{saving=true;defer{saving=false};if await store.perform("tf_technical_review",id:practice.id,changeID:changeID,version:practice.workflow_version ?? 0,action:waiting ? "request":"ready",data:["task":task.id,"confirmed":confirmed ? "true":"false","supplier_needed":supplier ? "true":"false","supplier_confirmed":supplierConfirmed ? "true":"false","notes":note]){dismiss()}}}}
            .alert("Controlla la verifica",isPresented:Binding(get:{store.error != nil},set:{if !$0 {store.error=nil}})){Button("Ho capito"){store.error=nil}}message:{Text(store.error ?? "")}
        }
        #if os(macOS)
        .frame(minWidth:560,minHeight:520)
        #endif
    }
}
