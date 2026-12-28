import SwiftUI

struct NoteListView: View {
    let model: NoteListModel

    var body: some View {
        List(Array(model.rows.enumerated()), id: \.offset) { _, row in
            switch row {
            case .note(let note): Text(note.title)
            }
        }
        .task { await model.load() }
    }
}
