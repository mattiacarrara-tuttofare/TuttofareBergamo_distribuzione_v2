import Foundation

public struct ServiceKind: Identifiable, Sendable {
    public let id: String
    public let label: String
    public let detail: String
    public let symbol: String
}

public enum ServiceCatalog {
    // Stable stored values preserve the practices already created with the first four choices.
    public static let all: [ServiceKind] = [
        .init(id: "Elettrico", label: "Elettrica", detail: "Impianti, quadri e illuminazione", symbol: "bolt"),
        .init(id: "Idraulico", label: "Idraulica e climatizzazione", detail: "Acqua, bagni, riscaldamento e clima", symbol: "drop"),
        .init(id: "Muratura", label: "Edilizia e muratura", detail: "Ristrutturazioni, cartongesso e ripristini", symbol: "building.2"),
        .init(id: "Tinteggiatura", label: "Tinteggiatura", detail: "Pareti, superfici e finiture", symbol: "paintbrush"),
        .init(id: "Fotovoltaico", label: "Fotovoltaico", detail: "Impianti, accumulo e manutenzione", symbol: "sun.max"),
        .init(id: "Coordinamento lavori", label: "Coordinamento lavori", detail: "Pianificazione e gestione delle lavorazioni", symbol: "person.2"),
        .init(id: "Manutenzione programmata", label: "Manutenzione programmata", detail: "Controlli e interventi periodici", symbol: "calendar.badge.clock"),
        .init(id: "Altro", label: "Altro servizio", detail: "Descrivi la richiesta nelle note", symbol: "wrench.and.screwdriver")
    ]
    public static var values: [String] { all.map(\.id) }
    public static func label(_ value: String) -> String { all.first { $0.id == value }?.label ?? value }
}
