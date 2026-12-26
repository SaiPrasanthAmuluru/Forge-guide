import SwiftUI

struct DiaryView: View {
    let model: DiaryModel
    let export: DiaryExportModel
    @State private var text = ""

    var body: some View {
        List {
            TextField("What did you do?", text: $text)
            Button("Add") {
                let entry = text
                text = ""
                DraftBox.clear()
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
        .onChange(of: text) { DraftBox.keep(text) }
        .toolbar {
            Button("Export") { export.start(model.entries) }
                .disabled(export.running)
        }
        .task {
            text = DraftBox.last
            await model.load()
        }
    }
}
