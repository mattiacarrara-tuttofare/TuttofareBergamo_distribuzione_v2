import Foundation

/// Presentation only; the cloud enforces the same visibility and assignment rules.
public enum CalendarAccess {
    public static func scopes(for person:Person)->[String] {
        ["team"] + (person != .ale ? ["office"]:[]) + (person != .fabiana ? ["technical"]:[])
    }
    public static func people(in scope:String,for person:Person)->[Person] {
        switch scope {
        case "team": return Person.allCases
        case "office": return person == .ale ? []:[.mattia,.fabiana]
        case "technical": return person == .fabiana ? []:[.mattia,.ale]
        default: return []
        }
    }
    public static func label(_ scope:String)->String {
        switch scope {case "team":return "Impegni del team";case "office":return "Ufficio";default:return "Tecnici"}
    }
    public static func visibility(_ scope:String)->String {
        switch scope {
        case "team":return "Visibile a Mattia, Fabi, a chi lo crea e alla persona assegnata"
        case "office":return "Riservato a Mattia e Fabi"
        default:return "Riservato a Mattia e Ale"
        }
    }
}
