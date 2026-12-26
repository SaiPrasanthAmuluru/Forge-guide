import SwiftUI

struct YearView: View {
    let repository: YearRepository
    @State private var year = Calendar.current.component(.year, from: .now)

    var body: some View {
        let summary = repository.summary(of: year)
        Form {
            Stepper("Year \(year.formatted(.number.grouping(.never)))", value: $year, in: 2000...2100)
            LabeledContent("Entries", value: summary.entries, format: .number)
            LabeledContent("Photos", value: summary.photos, format: .number)
            if let month = summary.busiestMonth {
                LabeledContent("Busiest month", value: Calendar.current.monthSymbols[month - 1])
            }
        }
    }
}
