import SwiftUI

struct NoteListView: View {
    let model: NoteListModel
    @State private var text = ""

    var body: some View {
        List(Array(model.rows.enumerated()), id: \.offset) { _, row in
            switch row {
            case .note(let note): NoteRow(note: note)
            case .banner(let message): Label(message, systemImage: "megaphone")
            }
        }
        .searchable(text: $text)
        .onChange(of: text) { _, new in
            Task {
                if new.isEmpty {
                    model.clear()
                    await model.load()
                } else {
                    await model.search(new)
                }
            }
        }
        .toolbar {
            if model.canRetry {
                Button("Try again") { Task { await model.load() } }
            }
        }
        .task { await model.load() }
    }
}
