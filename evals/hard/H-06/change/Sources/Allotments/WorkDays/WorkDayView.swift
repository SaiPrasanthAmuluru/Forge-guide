import SwiftUI

struct WorkDayView: View {
    let model: WorkDayModel
    let member: Member
    let api: API
    @State private var joining: Int?
    @State private var problem: String?

    var body: some View {
        List {
            if let text = problem ?? model.message { Text(text) }
            ForEach(model.days) { day in
                HStack {
                    VStack(alignment: .leading) {
                        Text(day.job)
                        Text(day.day, format: .dateTime.weekday().day().month()).font(.caption)
                        Text("\(day.helpers.count) of \(day.places) places taken").font(.caption)
                    }
                    Spacer()
                    if day.helpers.contains(member) {
                        Text("You are in")
                    } else {
                        Button("Join") { Task { await join(day) } }
                            .disabled(day.isFull || joining != nil)
                    }
                }
            }
        }
        .task { await model.load() }
    }

    private func join(_ day: WorkDay) async {
        joining = day.id
        defer { joining = nil }
        do {
            try await api.post("workdays/\(day.id)/helpers", member)
            problem = nil
            await model.load()
        } catch {
            problem = "You could not be added."
        }
    }
}
