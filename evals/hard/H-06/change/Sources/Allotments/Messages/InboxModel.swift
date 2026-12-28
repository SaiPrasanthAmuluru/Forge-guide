import Foundation
import Observation

@MainActor
@Observable
final class InboxModel {
    private(set) var rows: [InboxRowModel] = []
    private(set) var message: String?
    private let repository: MessageRepository

    init(repository: MessageRepository) {
        self.repository = repository
    }

    func load() async {
        do {
            rows = try await repository.conversations().map { InboxRowModel(conversation: $0, repository: repository) }
            message = nil
        } catch {
            message = "The messages could not be loaded."
        }
    }
}

@MainActor
@Observable
final class InboxRowModel: Identifiable {
    let conversation: Conversation
    private(set) var unread = 0
    private let repository: MessageRepository

    init(conversation: Conversation, repository: MessageRepository) {
        self.conversation = conversation
        self.repository = repository
        Task {
            while true {
                unread = (try? await repository.unread(in: conversation.id)) ?? unread
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }
}
