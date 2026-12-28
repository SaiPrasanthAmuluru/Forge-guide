import Foundation

/// Sends recipes that could not be sent when they were saved.
actor RecipeSync {
    private let server: RecipeServer
    private var waiting: [Recipe] = []
    private var running = false

    init(server: RecipeServer) {
        self.server = server
    }

    func add(_ recipes: [Recipe]) {
        waiting += recipes
        guard !running else { return }
        running = true
        Task { await run() }
    }

    private func run() async {
        while let next = waiting.first {
            do {
                try await server.send(next)
                waiting.removeFirst()
            } catch {
                try? await Task.sleep(for: .seconds(1))
            }
        }
        running = false
    }
}
