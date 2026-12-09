import SwiftUI
import TuttofareCore

struct CustomerEditor:View {
    @EnvironmentObject private var store:WorkspaceStore
    let customer:Customer
    @State private var change=UUID().uuidString
    @State private var first=""
    @State private var last=""
    @State private var address=""
    @State private var phone=""
    @State private var email=""
    @State private var notes=""
    @State private var billing=PartyDetails()
    var body:some View {
        OperationForm(title:"Anagrafica cliente",valid:!first.clean.isEmpty && !last.clean.isEmpty && !address.clean.isEmpty,save:{await store.saveCustomer(customer,change:change,first:first,last:last,address:address,phone:phone,email:email,notes:notes,billing:billing)}) {
            Section("Cliente"){TextField("Nome *",text:$first);TextField("Cognome *",text:$last);TextField("Indirizzo abituale *",text:$address);TextField("Telefono",text:$phone);TextField("Email",text:$email);TextField("Note",text:$notes,axis:.vertical).lineLimit(3...8)}
            Section("Dati di fatturazione"){PartyFields(party:$billing)}
            Section{Text("Le nuove pratiche useranno questi dati. L’indirizzo e i recapiti già registrati nei singoli lavori rimangono nello storico: puoi correggere quelli di una pratica aperta con «Modifica richiesta».").font(BrandFont.caption).foregroundStyle(.secondary)}
        }.onAppear{first=customer.first_name;last=customer.last_name;address=customer.address;phone=customer.phone;email=customer.email ?? "";notes=customer.notes ?? "";billing=customer.billing ?? PartyDetails();if billing.first_name.isEmpty{billing.first_name=customer.first_name};if billing.last_name.isEmpty{billing.last_name=customer.last_name};if billing.address.isEmpty{billing.address=customer.address}}
    }
}
struct PracticeDetailsEditor:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    @State private var change=UUID().uuidString
    @State private var first=""
    @State private var last=""
    @State private var title=""
    @State private var address=""
    @State private var phone=""
    @State private var notes=""
    @State private var contactName=""
    @State private var contactPhone=""
    @State private var updateCustomer=true
    private var customer:Customer? {store.workspace.customers.first{$0.id==practice.customer_id}}
    var body:some View {
        OperationForm(title:"Cliente e indicazioni",valid:!first.clean.isEmpty && !last.clean.isEmpty && !title.clean.isEmpty && !address.clean.isEmpty,save:{await store.perform("tf_practice_details",id:practice.id,changeID:change,version:practice.workflow_version ?? 0,action:"save",data:["first_name":first,"last_name":last,"title":title,"address":address,"phone":phone,"notes":notes,"contact_name":contactName,"contact_phone":contactPhone,"update_customer":updateCustomer && customer != nil && (first != practice.first_name || last != practice.last_name || phone != practice.phone) ? "true":"false","customer_version":String(customer?.version ?? 0)])}) {
            Section("Cliente"){TextField("Nome *",text:$first);TextField("Cognome *",text:$last);TextField("Telefono cliente",text:$phone);Toggle("Aggiorna nome e telefono anche in rubrica",isOn:$updateCustomer)}
            Section("Questo lavoro"){TextField("Lavoro richiesto *",text:$title,axis:.vertical);TextField("Indirizzo dell’intervento *",text:$address);Text("L’indirizzo può essere diverso dall’abitazione del cliente.").font(BrandFont.caption).foregroundStyle(.secondary)}
            Section("Contatto sul posto · facoltativo"){TextField("Nome del referente",text:$contactName);TextField("Numero da chiamare all’arrivo",text:$contactPhone)}
            Section("Note per chi va dal cliente"){TextField("Es. avvisare prima, entrare dal portone e girare a destra",text:$notes,axis:.vertical).lineLimit(4...10);Text("Le indicazioni si vedono anche nell’appuntamento del calendario.").font(BrandFont.caption).foregroundStyle(.secondary)}
        }.onAppear{first=practice.first_name;last=practice.last_name;title=practice.title;address=practice.address;phone=practice.phone;notes=practice.booking_notes;contactName=practice.contact_name ?? "";contactPhone=practice.contact_phone ?? ""}
    }
}
struct PracticeReminders:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    @State private var creating=false
    @State private var selected:Reminder?
    var body:some View {
        let items=store.workspace.reminders.filter{$0.practice==practice.id}
        VStack(alignment:.leading,spacing:12) {
            HStack{SectionHeading(title:"Incarichi aggiuntivi",subtitle:"Piccole attività e promemoria di questa pratica.");Spacer();if !["closed","rejected"].contains(practice.status){Button{creating=true}label:{Image(systemName:"plus").frame(minWidth:32,minHeight:32)}.buttonStyle(SecondaryActionStyle()).accessibilityLabel("Aggiungi incarico alla pratica")}}
            ForEach(items.filter{$0.status=="open"}){r in Button{selected=r}label:{ReminderCard(item:r)}.buttonStyle(.plain)}
            if items.contains(where:{$0.status != "open"}){DisclosureGroup("Incarichi conclusi o sospesi"){ForEach(items.filter{$0.status != "open"}){r in Button{selected=r}label:{ReminderCard(item:r)}.buttonStyle(.plain)}}}
            if items.isEmpty{Text("Nessun incarico aggiuntivo.").font(BrandFont.caption).foregroundStyle(.secondary)}
        }.sheet(isPresented:$creating){ReminderEditor(kind:"quick",initialPractice:practice.id)}.sheet(item:$selected){ReminderDetail(id:$0.id)}
    }
}
