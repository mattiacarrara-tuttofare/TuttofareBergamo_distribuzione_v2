import SwiftUI
import TuttofareCore

struct OperationForm<Content:View>:View {
    @EnvironmentObject private var store:WorkspaceStore
    @Environment(\.dismiss) private var dismiss
    let title:String
    var saveTitle="Salva"
    var valid=true
    let save:() async -> Bool
    @ViewBuilder let content:Content
    @State private var busy=false
    var body:some View {
        NavigationStack {
            Form {content}.brandedForm().disabled(busy).brandedNavigation().navigationTitle(title)
                .toolbar {ToolbarItem(placement:.cancellationAction){Button("Annulla"){dismiss()}.disabled(busy)}}
                .safeAreaInset(edge:.bottom,spacing:0) {
                    ActionFooter(title:saveTitle,busy:busy,enabled:valid,hint:valid ? "":"Compila i campi richiesti per salvare.") {
                        Task{busy=true;defer{busy=false};if await save(){dismiss()}}
                    }
                }
                .interactiveDismissDisabled(busy)
                .alert("Controlla i dati",isPresented:Binding(get:{store.error != nil},set:{if !$0 {store.error=nil}})){Button("Ho capito"){store.error=nil}}message:{Text(store.error ?? "")}
        }
        #if os(macOS)
        .frame(minWidth:560,minHeight:580)
        #endif
    }
}
struct PracticeSelector:View {
    @EnvironmentObject private var store:WorkspaceStore
    @Binding var selected:String
    var body:some View {Picker("Cliente (facoltativo)",selection:$selected){Text("Nessun cliente · attività interna").tag("");ForEach(store.workspace.practices.filter{!["closed","rejected"].contains($0.status)}){Text($0.client+" · "+$0.title).tag($0.id)}}}
}
extension View {
    @ViewBuilder func numberKeyboard()->some View {
        #if os(iOS)
        self.keyboardType(.decimalPad)
        #else
        self
        #endif
    }
}
extension String {
    var clean:String {trimmingCharacters(in:.whitespacesAndNewlines)}
    var decimalValue:Double? {Double(replacingOccurrences(of:",",with:"."))}
}
