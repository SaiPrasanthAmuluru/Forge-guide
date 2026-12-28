import Foundation

actor RecipeRepository {
    private let store: RecipeStore
    private let server: RecipeServer
    private let sync: RecipeSync

    init(store: RecipeStore, server: RecipeServer) {
        self.store = store
        self.server = server
        sync = RecipeSync(server: server)
    }

    func recipes() async throws -> [Recipe] {
        try await store.all()
    }

    func save(_ recipe: Recipe) async throws {
        try await store.save([recipe])
        do {
            try await server.send(recipe)
        } catch {
            await sync.add([recipe])
        }
    }

    func add(_ recipes: [Recipe]) async throws {
        try await store.save(recipes)
        await sync.add(recipes)
    }

    nonisolated func count(using word: String) -> Int {
        store.count(using: word)
    }
}
