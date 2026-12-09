import SwiftUI
import TuttofareCore

struct AgendaEditRoute:Identifiable {let id=UUID();let event:AgendaEvent;let date:Date}
struct AgendaEventEditor:View {
    @EnvironmentObject private var store:WorkspaceStore
    @Environment(\.dismiss) private var dismiss
    let event:AgendaEvent
    @State var date:Date
    @State private var confirmDelete=false
    @State private var deletingSeries=false
    @State private var details=false
    @State private var editCalendar=false
    @State private var editPeriod=false
    private var kind:String {event.id.hasPrefix("calendar-") ? "calendar":event.id.hasPrefix("quick-") ? "quick":event.id.hasPrefix("survey-") ? "survey":"work"}
    private var entity:String {String(event.id.dropFirst(kind=="calendar" ? 9:kind=="quick" ? 6:kind=="survey" ? 7:5))}
    private var practice:Practice? {store.workspace.practices.first{$0.id==(event.practiceID ?? entity)}}
    private var item:CalendarItem? {store.workspace.calendar.first{$0.id==entity}}
    private var reminder:Reminder? {store.workspace.reminders.first{$0.id==entity}}
    private var version:Int {item?.version ?? reminder?.version ?? practice?.workflow_version ?? 0}
    private var canEdit:Bool {!event.id.hasPrefix("visit-") && store.isCloud && (kind=="calendar" || (kind=="quick" ? (store.person == .mattia || reminder?.creator_name == store.person.rawValue):store.person.canBook)) && !(kind=="survey" && practice?.survey_completed_at != nil) && (practice == nil || !["documents","closed","rejected"].contains(practice!.status))}
    var body:some View {
        OperationForm(title:"Appuntamento",saveTitle:"Salva spostamento",valid:canEdit,save:{await change("move")}) {
            Section {Text(event.title).font(BrandFont.title2.bold());Text(event.detail);Label(event.person.isEmpty ? "Da assegnare":Person.label(event.person),systemImage:"person");Text(event.kind).foregroundStyle(.secondary);Text(event.scheduleLabel).font(BrandFont.subheadline)}
            if let practice {Section {PracticeContactCard(practice:practice)}}
            Section("Sposta appuntamento") {ConfirmedDatePicker("Giorno e ora",selection:$date,dateOnly:event.allDay).disabled(!canEdit);Text("La durata rimane invariata. Prima del salvataggio viene controllata la disponibilità.").font(BrandFont.caption)}
            if let linked=item?.linked_reminder {Section("Incarico da controllare"){OfficeAssignmentLink(id:linked)}}
            if let item {Section {Button("Modifica orari, durata e dettagli"){editCalendar=true}.sheet(isPresented:$editCalendar){CalendarEntryView(item:item,date:date,scope:item.scope)}}}
            if let practice, canEdit, ["survey","work"].contains(kind) {Section {Button("Modifica durata · giornata o più giorni"){editPeriod=true}.sheet(isPresented:$editPeriod){WorkflowSheet(practice:practice,intent:kind == "survey" ? .reschedule_survey:.schedule_work)}}}
            if let id=event.practiceID {Section {NavigationLink("Apri la scheda cliente"){PracticeView(id:id)}}}
            if let reminder {Section {NavigationLink("Apri incarico"){ReminderDetail(id:reminder.id)}}}
            if canEdit {Section {Button("Cancella appuntamento",role:.destructive){deletingSeries=false;confirmDelete=true};if item?.series_id != nil {Button("Cancella questa e le successive",role:.destructive){deletingSeries=true;confirmDelete=true}};Text("Rimuove l’appuntamento dal calendario. La scheda cliente e i documenti restano conservati.").font(BrandFont.caption)}}
        }.confirmationDialog(deletingSeries ? "Cancellare questa data e tutte le successive?":"Cancellare questo appuntamento?",isPresented:$confirmDelete,titleVisibility:.visible){Button("Cancella appuntamento",role:.destructive){Task{if await change(deletingSeries ? "cancel_series":"cancel"){dismiss()}}};Button("Mantieni",role:.cancel){}}
    }
    private func change(_ action:String) async -> Bool {
        await store.perform("tf_agenda_change",id:entity,changeID:UUID().uuidString,version:version,action:action,data:["kind":kind,"date":RomeDate.string(date)])
    }
}
