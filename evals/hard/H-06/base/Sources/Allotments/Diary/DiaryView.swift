import SwiftUI

struct DiaryView: View {
    let model: DiaryModel
    @State private var text = ""

    var body: some View {
        List {
            TextField("What did you do?", text: $text)
            Button("Add") {
                let entry = text
                text = ""
                Task { await model.add(entry) }
            }
            .disabled(text.isEmpty)
            ForEach(model.entries) { entry in
                VStack(alignment: .leading) {
                    Text(entry.day, format: .dateTime.day().month().year())
                    Text(entry.text)
                }
            }
        }
        .task { await model.load() }
    }
}
