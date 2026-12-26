import Foundation
import Observation

@MainActor
@Observable
final class RecipeListModel {
    private(set) var recipes: [Recipe] = []
    private(set) var message: String?
    private(set) var importing = false
    private(set) var matches = 0
    private let importer = CookbookImporter()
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

    func importCookbook(from file: URL) {
        importing = true
        Task {
            defer { importing = false }
            do {
                let found = try importer.recipes(in: file)
                try await repository.add(found)
                message = "\(found.count) recipes added."
            } catch {
                message = "The cookbook could not be read."
            }
        }
    }

    func searchChanged(to word: String) {
        matches = repository.count(using: word)
    }
}
