import Foundation

struct YearSummary: Equatable {
    var entries = 0
    var photos = 0
    var busiestMonth: Int?

    init(_ diary: [DiaryEntry], year: Int, calendar: Calendar = .current) {
        let own = diary.filter { calendar.component(.year, from: $0.day) == year }
        entries = own.count
        photos = own.count { $0.photo != nil }
        let months = Dictionary(grouping: own) { calendar.component(.month, from: $0.day) }
        busiestMonth = months.max { ($0.value.count, $1.key) < ($1.value.count, $0.key) }?.key
    }
}
