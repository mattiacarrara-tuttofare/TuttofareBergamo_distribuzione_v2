import SwiftUI
import TuttofareCore

/// Uses only the assignments already authorized in the current snapshot.
struct OfficeAssignmentLink:View {
    @EnvironmentObject private var store:WorkspaceStore
    let id:String
    var body:some View {
        if let r=store.workspace.reminders.first(where:{$0.id==id}) {
            VStack(alignment:.leading,spacing:8){
                Label(r.status=="done" ? "Incarico completato":r.blocked_reason.isEmpty ? "Incarico ancora da fare":"Incarico bloccato",systemImage:r.status=="done" ? "checkmark.circle.fill":"clock").font(BrandFont.headline)
                Text(r.title).font(BrandFont.subheadline)
                Text("Deve farlo "+Person.label(r.recipient)).font(BrandFont.caption).foregroundStyle(.secondary)
                NavigationLink("Apri incarico collegato"){ReminderDetail(id:id)}.buttonStyle(SecondaryActionStyle())
                Text("Spuntare il controllo Ufficio non completa l’incarico del collega.").font(BrandFont.caption).foregroundStyle(.secondary)
            }
        } else {Text("L’incarico collegato non è disponibile al tuo account.").font(BrandFont.caption)}
    }
}

struct OfficeCheckPanel:View {
    @EnvironmentObject private var store:WorkspaceStore
    let reminderID:String
    let create:()->Void
    private var checks:[CalendarItem]{store.workspace.calendar.filter{$0.linked_reminder==reminderID}}
    var body:some View {
        Panel {
            VStack(alignment:.leading,spacing:10) {
                Text("Controllo in Ufficio").font(BrandFont.headline)
                Text("Il collega riceve soltanto l’incarico. Il tuo promemoria resta nel calendario di Mattia e Fabi.").font(BrandFont.caption).foregroundStyle(.secondary)
                Button("Ricordami di controllare",action:create).buttonStyle(SecondaryActionStyle())
                ForEach(checks) {c in
                    VStack(alignment:.leading,spacing:4){
                        Text((c.done==1 ? "✓ ":"")+c.title).font(BrandFont.caption)
                        if let date=RomeDate.parse(c.due){Text(date,format:.dateTime.day().month().hour().minute()).font(BrandFont.caption2)}
                    }
                }
            }
        }
    }
}
