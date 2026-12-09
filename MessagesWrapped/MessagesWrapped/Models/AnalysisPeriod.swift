import Foundation

enum AnalysisPeriod: Hashable, Identifiable {
    case year(Int)
    case allTime

    var id: String { label }

    var label: String {
        switch self {
        case .year(let y): return String(y)
        case .allTime: return "All Time"
        }
    }

    /// "your 2026" / "all time"
    var phrase: String {
        switch self {
        case .year(let y): return "in \(y)"
        case .allTime: return "of all time"
        }
    }

    func contains(_ date: Date, calendar: Calendar = .current) -> Bool {
        switch self {
        case .allTime: return true
        case .year(let y): return calendar.component(.year, from: date) == y
        }
    }

    static func defaultOptions(now: Date = Date(), calendar: Calendar = .current) -> [AnalysisPeriod] {
        let year = calendar.component(.year, from: now)
        return [.year(year), .year(year - 1), .allTime]
    }
}
