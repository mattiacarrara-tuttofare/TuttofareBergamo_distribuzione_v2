import SwiftUI
import TuttofareCore

struct PracticeSectionBar: View {
    @Binding var selection: PracticeSection
    @Environment(\.dynamicTypeSize) private var size
    var body: some View {
        Group {
            if size.isAccessibilitySize { VStack(spacing: 4) { items } }
            else { HStack(spacing: 4) { items } }
        }.padding(5).background(Brand.muted, in: RoundedRectangle(cornerRadius:BrandRadius.card)).padding(.horizontal, 20).padding(.vertical, 12).background(Brand.background)
    }
    private var items: some View {
        ForEach(PracticeSection.allCases) { item in
            Button { selection = item } label: {
                HStack(spacing: 5) {
                    Text(item == .summary ? "Da fare" : item.rawValue).font(BrandFont.caption.weight(.semibold)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }.frame(maxWidth: .infinity, minHeight: 44)
                    .foregroundStyle(selection == item ? Color.white : Color.secondary)
                    .background(selection == item ? Brand.ink : .clear, in: RoundedRectangle(cornerRadius:BrandRadius.control))
            }.buttonStyle(.plain).accessibilityAddTraits(selection == item ? .isSelected : [])
        }
    }
}

struct NextStepCard: View {
    let step: PracticeStep
    let action: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Circle().fill(Brand.accent).frame(width: 6, height: 6)
                Eyebrow(title: step.action == nil ? "Situazione attuale" : "Il prossimo passo")
                Spacer(minLength: 0)
            }
            if step.action == nil { Text(step.title).font(BrandFont.title3.bold()) }
            Text(step.detail).font(BrandFont.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if !step.responsible.isEmpty { Label(Person.label(step.responsible), systemImage: "person.crop.circle").font(BrandFont.caption.weight(.semibold)) }
            if step.action != nil {
                Button(action: action) { HStack { Text(step.title); Spacer(minLength: 8); Image(systemName: "arrow.right") } }.buttonStyle(PrimaryActionStyle())
            }
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
            .background(Brand.surface, in: RoundedRectangle(cornerRadius:BrandRadius.card, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius:BrandRadius.card).stroke(Brand.accent.opacity(0.2)))
    }
}

struct ClientContactButtons: View {
    let practice: Practice
    var body: some View {
        HStack(spacing: 10) {
            if let url = ClientContact.phoneURL(practice.phone) {
                Link(destination: url) { Label("Chiama", systemImage: "phone").frame(maxWidth: .infinity) }.buttonStyle(SecondaryActionStyle())
            }
            if let url = ClientContact.directionsURL(practice.address) {
                Link(destination: url) { Label("Indicazioni", systemImage: "location").frame(maxWidth: .infinity) }.buttonStyle(SecondaryActionStyle())
            }
        }
    }
}

extension View {
    @ViewBuilder func visitPresentation<Content: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Content) -> some View {
        #if os(iOS)
        self.fullScreenCover(isPresented: isPresented, content: content)
        #else
        self.sheet(isPresented: isPresented) { content().frame(minWidth: 600, minHeight: 700) }
        #endif
    }
}

struct ClientVisitView: View {
    @EnvironmentObject private var store: WorkspaceStore
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var note = false
    @State private var photos = false
    @State private var workflow: WorkflowIntent?
    @State private var signature: Report?
    @State private var details = false
    @State private var message: String?
    private var practice: Practice? { store.workspace.practices.first { $0.id == id } }
    var body: some View {
        NavigationStack {
            Group {
                if let p = practice, PracticeGuide.canVisit(p, as: store.person) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 22) {
                            VStack(alignment: .leading, spacing: 10) {
                                Label("SONO DAL CLIENTE", systemImage: "location.circle.fill").font(BrandFont.caption.weight(.bold)).tracking(1).foregroundStyle(Brand.accent)
                                Text(p.client).font(BrandFont.largeTitle.bold())
                                Text(p.title).font(BrandFont.headline)
                                Text(p.address).font(BrandFont.subheadline).foregroundStyle(.secondary)
                            }
                            PracticeContactCard(practice:p)
                        ClientContactButtons(practice: p)
                            if p.phone.isEmpty { Text("Telefono non presente nella pratica.").font(BrandFont.caption).foregroundStyle(.secondary) }
                            VStack(spacing: 12) {
                                visitButton("Aggiungi foto", detail: "Scatta o scegli dalla libreria", symbol: "camera") { photos = true }.disabled(!store.isCloud)
                                visitButton(PracticeGuide.needsSurvey(p) ? "Scrivi i rilievi" : "Scrivi una nota", detail: PracticeGuide.needsSurvey(p) ? "Cosa hai visto e quali lavori servono" : "Resta nella pratica, con il tuo nome", symbol: "square.and.pencil") { note = true }
                            }
                            if !store.isCloud { Text("Prova grafica: i rilievi sono in memoria. Le foto e le assegnazioni si provano dopo l’accesso al cloud.").font(BrandFont.caption).foregroundStyle(.secondary) }
                            savedInfo(p)
                            Button { details = true } label: { Label("Apri tutta la pratica", systemImage: "folder").frame(maxWidth: .infinity) }.buttonStyle(SecondaryActionStyle())
                        }.padding(22).frame(maxWidth: 680).frame(maxWidth: .infinity)
                    }.background(Brand.background)
                        .safeAreaInset(edge: .bottom, spacing: 0) { footer(p) }
                        .sheet(isPresented: $note) { if PracticeGuide.needsSurvey(p) { SurveyView(practice: p) } else { ObservationEditor(practice: p) } }
                        .sheet(isPresented: $photos) { FileUploadView(practice: p) }
                        .sheet(item: $workflow) { WorkflowSheet(practice: p, intent: $0) }
                        .sheet(item: $signature) { ReportSignatureView(practice: p, report: $0) }
                        .navigationDestination(isPresented: $details) { PracticeView(id: id) }
                } else {
                    ContentUnavailableView("La visita è conclusa", systemImage: "checkmark.circle", description: Text("Apri la pratica per ritrovare tutti i dati."))
                }
            }.brandedNavigation().navigationTitle("Dal cliente")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Chiudi") { dismiss() } } }
        }.safeAreaInset(edge: .bottom, spacing: 0) { ChecklistSaveBar() }
            .alert("Prova grafica", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("Ho capito") { message = nil } } message: { Text(message ?? "") }
    }
    private func visitButton(_ title: String, detail: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: symbol).font(BrandFont.title2).foregroundStyle(Brand.accent).frame(width: 52, height: 52).background(Brand.tint, in: RoundedRectangle(cornerRadius: 16))
                VStack(alignment: .leading, spacing: 5) { Text(title).font(BrandFont.headline); Text(detail).font(BrandFont.caption).foregroundStyle(.secondary) }
                Spacer(minLength: 0); Image(systemName: "chevron.right").font(BrandFont.caption).foregroundStyle(.secondary)
            }.padding(18).frame(maxWidth: .infinity, alignment: .leading).background(Brand.surface, in: RoundedRectangle(cornerRadius:BrandRadius.card)).overlay(RoundedRectangle(cornerRadius:BrandRadius.card).stroke(Brand.line))
        }.buttonStyle(.plain)
    }
    private func savedInfo(_ p: Practice) -> some View {
        let count = store.workspace.photos.filter { $0.practice == p.id }.count
        let observations = store.workspace.observations.filter { $0.practice == p.id }
        return Panel {
            VStack(alignment: .leading, spacing: 12) {
                Eyebrow(title: "Già nella pratica")
                Label(count == 1 ? "1 foto salvata" : "\(count) foto salvate", systemImage: "photo.on.rectangle")
                if PracticeGuide.needsSurvey(p) {
                    Label(p.survey_notes.isEmpty ? "Rilievi da compilare" : "Rilievi salvati", systemImage: p.survey_notes.isEmpty ? "square.and.pencil" : "checkmark.circle")
                    if !p.categories.isEmpty { Text(p.categories.joined(separator: " · ")).font(BrandFont.caption).foregroundStyle(.secondary) }
                } else { Label("\(observations.count) appunti salvati", systemImage: "text.bubble") }
                if !store.pending.isEmpty { Text("Gli elementi in attesa di invio compaiono dopo la conferma del cloud.").font(BrandFont.caption).foregroundStyle(.secondary) }
            }.font(BrandFont.subheadline)
        }
    }
    private func footer(_ p: Practice) -> some View {
        let step = PracticeGuide.next(p, in: store.workspace, as: store.person)
        let title: String = step.action == .field ? "Compila il sopralluogo" : step.title
        return ActionFooter(title: step.action == nil ? "Torna alla pratica" : title, symbol: "arrow.right", hint: step.action == .field ? "Servono i rilievi e il tipo di lavoro." : "") {
            switch step.action {
            case .field, .survey: note = true
            case .workflow(let raw):
                if store.isCloud { workflow = WorkflowIntent(rawValue: raw) }
                else { message = "La bozza è salvata in memoria. Per assegnare le verifiche serve l’accesso al cloud." }
            case .signature(let id): signature = store.workspace.reports.first { $0.id == id }
            default: details = true
            }
        }
    }
}
