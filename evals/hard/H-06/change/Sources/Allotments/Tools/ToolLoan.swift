import Foundation

struct Tool: Identifiable, Codable, Sendable, Hashable {
    let id: Int
    var name: String
    var shelf: String
}

struct ToolLoan: Identifiable, Codable, Sendable, Hashable {
    let id: Int
    var tool: Tool
    var member: Member
    var taken: Date
    var returned: Date?

    /// The day a tool is taken is day 1.
    func day(on date: Date, calendar: Calendar = .current) -> Int {
        let from = calendar.startOfDay(for: taken)
        let to = calendar.startOfDay(for: returned ?? date)
        return (calendar.dateComponents([.day], from: from, to: to).day ?? 0) + 1
    }
}

enum ToolFee {
    static let freeDays = 14
    static let centsPerDay = 50

    static func cents(for loan: ToolLoan, on date: Date, calendar: Calendar = .current) -> Int {
        let day = loan.day(on: date, calendar: calendar)
        guard day >= freeDays else { return 0 }
        return (day - freeDays + 1) * centsPerDay
    }
}
