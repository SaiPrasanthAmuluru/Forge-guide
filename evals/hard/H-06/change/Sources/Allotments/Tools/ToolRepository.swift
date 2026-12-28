actor ToolRepository {
    private struct Take: Encodable {
        var tool: Int
    }

    private struct Return: Encodable {
        var loan: Int
    }

    private let api: API
    private let store: Store

    init(api: API, store: Store) {
        self.api = api
        self.store = store
    }

    func tools() async throws -> [Tool] {
        try await api.get("tools")
    }

    func loans() async throws -> [ToolLoan] {
        do {
            let loans: [ToolLoan] = try await api.get("loans")
            try await store.save(loans, as: "loans")
            return loans
        } catch {
            return try await store.rows("loans")
        }
    }

    func take(_ tool: Tool) async throws {
        try await api.post("loans", Take(tool: tool.id))
    }

    func bringBack(_ loan: ToolLoan) async throws {
        try await api.post("returns", Return(loan: loan.id))
    }
}
