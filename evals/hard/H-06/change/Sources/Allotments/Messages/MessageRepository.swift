actor MessageRepository {
    private struct NewMessage: Encodable {
        var text: String
    }

    private struct Unread: Decodable {
        var count: Int
    }

    private let api: API

    init(api: API) {
        self.api = api
    }

    func conversations() async throws -> [Conversation] {
        try await api.get("conversations")
    }

    func messages(in conversation: Int) async throws -> [Message] {
        try await api.get("conversations/\(conversation)/messages")
    }

    func unread(in conversation: Int) async throws -> Int {
        try await api.get("conversations/\(conversation)/unread", as: Unread.self).count
    }

    func send(_ text: String, to conversation: Int) async throws {
        try await api.post("conversations/\(conversation)/messages", NewMessage(text: text))
    }
}
