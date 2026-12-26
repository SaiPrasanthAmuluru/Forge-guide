import Foundation
import Observation

@MainActor
@Observable
final class ConversationModel {
    let conversation: Conversation
    private(set) var messages: [Message] = []
    private(set) var sending = false
    private(set) var problem: String?
    private let repository: MessageRepository

    init(conversation: Conversation, repository: MessageRepository) {
        self.conversation = conversation
        self.repository = repository
    }

    /// The newest message of each author, for the line of names above the messages.
    var latest: [Member: Message] {
        Dictionary(uniqueKeysWithValues: messages.sorted { $0.sent < $1.sent }.map { ($0.author, $0) })
    }

    func load() async {
        do {
            messages = try await repository.messages(in: conversation.id).sorted { $0.sent < $1.sent }
            problem = nil
        } catch {
            problem = "The messages could not be loaded."
        }
    }

    /// Returns whether the text was sent, so that the view can keep it when it was not.
    func send(_ text: String) async -> Bool {
        guard !sending else { return false }
        sending = true
        defer { sending = false }
        do {
            try await repository.send(text, to: conversation.id)
        } catch {
            problem = "The message was not sent."
            return false
        }
        await load()
        return true
    }
}
