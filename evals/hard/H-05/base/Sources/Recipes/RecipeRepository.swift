import Foundation

actor RecipeRepository {
    private let store: RecipeStore
    private let server: RecipeServer

    init(store: RecipeStore, server: RecipeServer) {
        self.store = store
        self.server = server
    }

    func recipes() async throws -> [Recipe] {
        try await store.all()
    }

    func save(_ recipe: Recipe) async throws {
        try await store.save([recipe])
        try await server.send(recipe)
    }
}
