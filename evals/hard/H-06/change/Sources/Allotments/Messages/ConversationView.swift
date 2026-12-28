import SwiftUI

struct ConversationView: View {
    let model: ConversationModel
    @State private var text = ""

    var body: some View {
        VStack {
            ScrollView(.horizontal) {
                HStack {
                    ForEach(model.conversation.members) { member in
                        VStack {
                            Text(member.name)
                            if let last = model.latest[member] {
                                Text(last.sent, format: .relative(presentation: .named)).font(.caption)
                            }
                        }
                    }
                }
            }
            List(model.messages) { message in
                VStack(alignment: .leading) {
                    Text(message.author.name).font(.caption)
                    Text(message.text)
                }
            }
            if let problem = model.problem { Text(problem) }
            HStack {
                TextField("Message", text: $text)
                Button("Send") {
                    let sent = text
                    Task { if await model.send(sent), text == sent { text = "" } }
                }
                .disabled(text.isEmpty || model.sending)
            }
        }
        .task { await model.load() }
    }
}
