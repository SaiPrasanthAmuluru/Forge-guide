import Foundation
import Observation

@MainActor
@Observable
final class ToolListModel {
    private(set) var tools: [Tool] = []
    private(set) var loans: [ToolLoan] = []
    private(set) var busy: Set<Int> = []
    private(set) var message: String?
    private let repository: ToolRepository

    init(repository: ToolRepository) {
        self.repository = repository
    }

    func load() async {
        do {
            async let tools = repository.tools()
            async let loans = repository.loans()
            (self.tools, self.loans) = try await (tools, loans)
            message = nil
        } catch {
            message = "The tools could not be loaded."
        }
    }

    func loan(of tool: Tool) -> ToolLoan? {
        loans.first { $0.tool.id == tool.id && $0.returned == nil }
    }

    func take(_ tool: Tool) async {
        await change(tool) { try await self.repository.take(tool) }
    }

    func bringBack(_ loan: ToolLoan) async {
        await change(loan.tool) { try await self.repository.bringBack(loan) }
    }

    private func change(_ tool: Tool, _ work: () async throws -> Void) async {
        guard busy.insert(tool.id).inserted else { return }
        defer { busy.remove(tool.id) }
        do {
            try await work()
            await load()
        } catch {
            message = "\(tool.name) could not be changed."
        }
    }
}
