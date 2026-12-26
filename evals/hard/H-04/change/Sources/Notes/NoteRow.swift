import SwiftUI

struct NoteRow: View {
    let note: Note

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(note.title).font(.headline)
            Text(preview).lineLimit(3)
        }
        .accessibilityElement(children: .combine)
    }

    private var preview: AttributedString {
        RichText.make(note.html)
    }
}
