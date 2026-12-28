import Observation

@MainActor
@Observable
final class RecipeListModel {
    private(set) var recipes: [Recipe] = []
    private(set) var message: String?
    private let repository: RecipeRepository

    init(repository: RecipeRepository) {
        self.repository = repository
    }

    func load() async {
        do {
            recipes = try await repository.recipes()
        } catch {
            message = "The recipes could not be read."
        }
    }
}
