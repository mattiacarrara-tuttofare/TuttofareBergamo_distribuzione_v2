import SwiftUI
import TuttofareCore

struct PartyFields:View {
    @Binding var party:PartyDetails
    var invoicing=true
    var body:some View {
        Picker("Tipo",selection:$party.kind){Text("Privato").tag("private");Text("Azienda").tag("company")}.pickerStyle(.segmented)
        if party.kind == "company" {TextField("Ragione sociale",text:$party.company_name);TextField("Partita IVA",text:$party.vat_number)}
        else {TextField("Nome",text:$party.first_name);TextField("Cognome",text:$party.last_name)}
        TextField("Codice fiscale",text:$party.tax_code)
        TextField(party.kind == "company" ? "Indirizzo della sede" : "Indirizzo di residenza",text:$party.address)
        DisclosureGroup("CAP, comune e provincia") {
            TextField("CAP",text:$party.postal_code);TextField("Comune",text:$party.city);TextField("Provincia",text:$party.province)
        }
        if invoicing && party.kind == "company" {
            TextField("Codice destinatario SDI",text:$party.sdi)
            TextField("PEC",text:$party.pec)
        }
        TextField("Note aggiuntive",text:$party.notes,axis:.vertical).lineLimit(2...4)
    }
}
struct PartyReadout:View {
    let party:PartyDetails
    var invoicing=false
    var body:some View {
        VStack(alignment:.leading,spacing:7) {
            Text(party.fullName.isEmpty ? "Da compilare" : party.fullName).font(BrandFont.headline)
            if !party.tax_code.isEmpty {Text("Codice fiscale · "+party.tax_code).textSelection(.enabled)}
            if !party.vat_number.isEmpty {Text("Partita IVA · "+party.vat_number).textSelection(.enabled)}
            if !party.displayAddress.isEmpty {Text(party.displayAddress).textSelection(.enabled)}
            if invoicing && !party.sdi.isEmpty {Text("SDI · "+party.sdi).textSelection(.enabled)}
            if invoicing && !party.pec.isEmpty {Text("PEC · "+party.pec).textSelection(.enabled)}
            if !party.notes.isEmpty {Text(party.notes).foregroundStyle(.secondary)}
        }.font(BrandFont.subheadline).frame(maxWidth:.infinity,alignment:.leading)
    }
}
struct PracticePartiesCard:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    @State private var edit=false
    @State private var customer:Customer?
    private var electrical:Bool {practice.categories.contains("Elettrico")}
    var body:some View {
        if store.person.canBook || electrical || practice.property_owner?.complete == true {
            Panel {VStack(alignment:.leading,spacing:16) {
                SectionHeading(title:store.person.canBook ? "Fattura e proprietario" : "Proprietario dell’immobile",subtitle:store.person.canBook ? "Due soggetti distinti, nella stessa pratica." : "Dati per preparare la dichiarazione.")
                if store.person.canBook {DisclosureGroup("A chi fatturiamo") {PartyReadout(party:practice.billing_details ?? PartyDetails(),invoicing:true).padding(.top,10)}}
                if electrical || practice.property_owner?.complete == true {
                    if store.person.canBook {Text("Proprietario dell’immobile").font(BrandFont.subheadline.bold())}
                    PartyReadout(party:practice.property_owner ?? PartyDetails())
                    if let same=practice.owner_matches_billing {Label(same ? "Coincide con l’intestatario fattura" : "Diverso dall’intestatario fattura",systemImage:same ? "equal.circle":"person.2").font(BrandFont.caption)}
                    if let verified=RomeDate.parse(practice.owner_verified_at) {Label("Verificato da "+Person.label(practice.owner_verified_by ?? "")+" · "+verified.formatted(.dateTime.day().month().year()),systemImage:"checkmark.seal.fill").font(BrandFont.caption).foregroundStyle(Brand.accent)}
                    else {Label("Verifica di Fabi da completare",systemImage:"clock").font(BrandFont.caption).foregroundStyle(.secondary)}
                }
                if store.person.canBook && !["closed","rejected"].contains(practice.status) {
                    Button("Completa o verifica i dati"){edit=true}.buttonStyle(SecondaryActionStyle()).disabled(!store.isCloud)
                    if let c=store.workspace.customers.first(where:{$0.id==practice.customer_id}) {Button("Anagrafica cliente"){customer=c}.font(BrandFont.caption.weight(.semibold))}
                }
            }}.sheet(isPresented:$edit){PracticePartiesEditor(practice:practice)}.sheet(item:$customer){CustomerEditor(customer:$0)}
        }
    }
}
struct PracticePartiesEditor:View {
    @EnvironmentObject private var store:WorkspaceStore
    let practice:Practice
    @State private var billing=PartyDetails()
    @State private var owner=PartyDetails()
    @State private var same="unknown"
    @State private var verify=false
    @State private var change=UUID().uuidString
    private var effectiveOwner:PartyDetails {same == "yes" ? billing:owner}
    private var ready:Bool {same != "unknown" && billing.complete && effectiveOwner.complete}
    var body:some View {
        OperationForm(title:"Fattura e proprietario",saveTitle:verify ? "Salva e conferma verifica":"Salva dati",valid:!verify || ready,save:{await store.saveParties(practice,change:change,billing:billing,owner:owner,matches:same == "unknown" ? nil:same == "yes",verify:verify)}) {
            Section {Text(practice.surnameFirst).font(BrandFont.headline);Label(practice.address,systemImage:"mappin.and.ellipse");Text("Puoi salvare dati incompleti e completarli dopo. La verifica riguarda questo immobile e questa pratica.").font(BrandFont.caption).foregroundStyle(.secondary)}
            Section("A chi fatturiamo") {
                if let c=store.workspace.customers.first(where:{$0.id==practice.customer_id}) {Button("Usa i dati dell’anagrafica"){loadCustomer(c)}}
                PartyFields(party:$billing)
            }
            Section("Proprietario dell’immobile") {
                Picker("È anche l’intestatario della fattura?",selection:$same){Text("Da verificare").tag("unknown");Text("Sì, è la stessa persona o azienda").tag("yes");Text("No, è un altro soggetto").tag("no")}
                if same == "yes" {Label("Useremo i dati qui sopra: non devi riscriverli.",systemImage:"checkmark.circle").font(BrandFont.caption)}
                else if same == "no" {PartyFields(party:$owner,invoicing:false)}
            }
            Section("Controllo di Fabi") {
                Toggle("Ho verificato intestatario e proprietario",isOn:$verify).disabled(!ready)
                if !ready {Text("Per confermare: scegli se coincidono e completa identità, codice fiscale o partita IVA e indirizzo. Puoi intanto salvare la bozza.").font(BrandFont.caption).foregroundStyle(.secondary)}
                Text("Una modifica ai dati o all’indirizzo del lavoro richiede una nuova verifica. Il controllo dei codici è solo sul formato.").font(BrandFont.caption).foregroundStyle(.secondary)
            }
        }.onAppear{
            if let saved=practice.billing_details,!saved.fullName.isEmpty {billing=saved}
            else if let c=store.workspace.customers.first(where:{$0.id==practice.customer_id}) {loadCustomer(c)}
            owner=practice.property_owner ?? PartyDetails();same=practice.owner_matches_billing.map{$0 ? "yes":"no"} ?? "unknown"
        }.onChange(of:billing){_,_ in verify=false}.onChange(of:owner){_,_ in verify=false}.onChange(of:same){_,_ in verify=false}
    }
    private func loadCustomer(_ c:Customer){billing=c.billing ?? PartyDetails();if billing.first_name.isEmpty{billing.first_name=c.first_name};if billing.last_name.isEmpty{billing.last_name=c.last_name};if billing.address.isEmpty{billing.address=c.address};verify=false}
}
