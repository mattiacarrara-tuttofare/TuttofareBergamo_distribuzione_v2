import SwiftUI
import TuttofareCore

struct QuickTaskRow: View {
    @EnvironmentObject private var store: WorkspaceStore
    let task: WorkTask
    var client = ""
    var opensCard = true
    var inline = false
    @State private var action: WorkflowIntent?
    @State private var parties=false
    @State private var log=false
    @State private var upload=false
    private var missing: String? { ChecklistPlan.missingRequirement(task,in:store.workspace) }
    private var saving: Bool { store.savingTaskID == task.id }
    private var quick: Bool { ChecklistPlan.quickKeys.contains(task.workflow_key ?? "") }
    private var manageable: Bool { store.isCloud && ChecklistPlan.canManage(task, as: store.person) }
    private var selectable: Bool { ChecklistPlan.canCompleteNow(task, as: store.person) && missing == nil }
    private var practice: Practice? { store.workspace.practices.first { $0.id == task.practice } }
    private var directAction: WorkflowIntent? {
        guard let p = practice else { return nil }
        let step = PracticeGuide.next(p, in: store.workspace, as: store.person)
        if case .workflow(let raw) = step.action, task.workflow_key == "run_work" { return WorkflowIntent(rawValue: raw) }
        if task.workflow_key == "close_review", step.action != .workflow("close") { return nil }
        return ["quote_send": .quote_sent, "schedule": .schedule_work, "close_review": .close][task.workflow_key ?? ""]
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 10) {
                if quick && manageable && task.done == 0 {
                    Button { Task { await store.completeQuickTask(task) } } label: {
                        Group {
                            if saving { ProgressView().tint(Brand.accent) }
                            else { Image(systemName: "circle").font(.system(size: 28, weight: .medium)) }
                        }.frame(width: 46, height: 48).contentShape(Rectangle())
                    }.buttonStyle(.plain).foregroundStyle(selectable ? Brand.accent : Color.secondary.opacity(0.35))
                        .disabled(store.checklistSaving || !selectable)
                        .accessibilityLabel("Segna eseguito: " + task.shortTitle)
                        .accessibilityHint("Salva automaticamente. Nessuna nota obbligatoria.")
                } else {
                    Image(systemName: task.done == 1 ? "checkmark.circle.fill" : quick ? "circle" : "arrow.right.circle")
                        .font(.system(size: 24)).foregroundStyle(task.done == 1 ? Brand.accent : Color.secondary).frame(width: 46, height: 48)
                }
                NavigationLink { if opensCard {TaskView(id:task.id)} else {TaskDetailView(id: task.id)} } label: {
                    VStack(alignment: .leading, spacing: 5) {
                        if !client.isEmpty { Text(client).font(BrandFont.subheadline.bold()).foregroundStyle(Brand.ink) }
                        Text(task.shortTitle).font(BrandFont.subheadline.weight(.semibold)).foregroundStyle(Brand.ink).fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 6) {
                            if !inline { Text(Person.label(task.assignee)) }
                            if let due = RomeDate.parse(task.due), !inline || task.workflow_key == "followup" { if !inline { Text("·") }; Text(due, format: .dateTime.day().month(.abbreviated)) }
                        }.font(BrandFont.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right").font(BrandFont.caption).foregroundStyle(.secondary).frame(width: 28, height: 44)
                }.buttonStyle(.plain).accessibilityLabel("Note, allegati e dettagli: " + task.title)
            }
            if let practice, task.done == 0, manageable, ["quote_file","signed_quote","conformity"].contains(task.workflow_key ?? ""), missing != nil {
                Button("Allega PDF") { upload=true }.buttonStyle(SecondaryActionStyle())
            }
            if task.workflow_key == "owner_approval", manageable, task.done == 0, task.state == "ready" { Button("Approva il lavoro per il saldo") { action = .complete_task }.buttonStyle(PrimaryActionStyle()) }
            if saving { Label("Salvataggio…", systemImage: "arrow.triangle.2.circlepath").font(BrandFont.caption).foregroundStyle(Brand.accent) }
            if let failure = store.checklistFailures[task.id] { Text(failure).font(BrandFont.caption).foregroundStyle(Brand.accent) }
            if !task.blocked_reason.isEmpty {
                Label(task.blocked_reason, systemImage: "exclamationmark.circle").font(BrandFont.caption).foregroundStyle(Brand.accent)
            } else if let prerequisite = task.waits.first {
                Text("Prima: \(Person.label(prerequisite.assignee)) · \(prerequisite.title)").font(BrandFont.caption).foregroundStyle(.secondary)
            } else if task.state == "planned" {
                Text("Promemoria programmato").font(BrandFont.caption).foregroundStyle(.secondary)
            }
            if let missing, task.done == 0, task.state == "ready" {
                Text(missing).font(BrandFont.caption).foregroundStyle(.secondary)
                if task.workflow_key == "records" && manageable { Button("Registra ore lavorate") { log=true }.buttonStyle(SecondaryActionStyle()) }
            }
            if task.workflow_key == "owner_check" && manageable && task.state == "ready" {Button("Verifica intestatario e proprietario"){parties=true}.buttonStyle(SecondaryActionStyle())}
            if !quick && manageable && task.state == "ready", let directAction {
                Button(directAction.title) { action = directAction }.buttonStyle(SecondaryActionStyle()).disabled(store.checklistSaving)
            }
        }.padding(.horizontal, inline ? 0 : 14).padding(.vertical, inline ? 12 : 14)
            .background(Brand.surface, in: RoundedRectangle(cornerRadius:BrandRadius.card))
            .overlay(RoundedRectangle(cornerRadius:BrandRadius.card).stroke(inline ? Color.clear : Brand.line))
            .sheet(isPresented:$upload){if let practice {FileUploadView(practice:practice,task:task)}}
            .sheet(isPresented:$log){if let practice {WorkLogEditor(practice:practice)}}
            .sheet(isPresented:$parties){if let practice {PracticePartiesEditor(practice:practice)}}
            .sheet(item: $action) { intent in if let practice { WorkflowSheet(practice: practice, intent: intent, task: task) } }
    }
}

struct ChecklistSaveBar: View {
    @EnvironmentObject private var store: WorkspaceStore
    var body: some View {
        if store.checklistSaving || store.checklistFeedback != nil {
            HStack(spacing: 10) {
                if store.checklistSaving { ProgressView() }
                else { Image(systemName: "checkmark.circle.fill").foregroundStyle(Brand.accent) }
                Text(store.checklistSaving ? "Salvataggio automatico…" : store.checklistFeedback ?? "")
                    .font(BrandFont.caption.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if !store.checklistSaving { Button { store.checklistFeedback = nil } label: { Image(systemName: "xmark").frame(width: 44, height: 44) }.buttonStyle(.plain).accessibilityLabel("Chiudi conferma") }
            }.padding(.horizontal, 20).padding(.vertical, 4).background(Brand.surface).overlay(alignment: .top) { Divider() }
        }
    }
}

struct ClientWorkStatus: View {
    let practice: Practice
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Label(practice.workKindLabel, systemImage: practice.directoryGroup == "Preventivi" ? "doc.text" : practice.directoryGroup == "Archivio" ? "archivebox" : "checkmark.seal")
                .font(BrandFont.caption.weight(.bold)).foregroundStyle(Color(hex: practice.workKindColorHex))
                .padding(.horizontal, 9).padding(.vertical, 5)
                .background(Color(hex: practice.workKindColorHex).opacity(0.08), in: RoundedRectangle(cornerRadius:BrandRadius.badge))
            Text(practice.stageLabel).font(BrandFont.caption).foregroundStyle(.secondary)
        }
    }
}
