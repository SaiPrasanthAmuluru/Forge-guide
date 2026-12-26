import SwiftUI

struct InboxView: View {
    let model: InboxModel

    var body: some View {
        List {
            if let message = model.message { Text(message) }
            ForEach(model.rows) { row in
                HStack {
                    VStack(alignment: .leading) {
                        Text(row.conversation.title)
                        Text(row.conversation.members.map(\.name).formatted()).font(.caption)
                    }
                    Spacer()
                    if row.unread > 0 { Text(row.unread, format: .number) }
                }
            }
        }
        .refreshable { await model.load() }
        .task { await model.load() }
    }
}
