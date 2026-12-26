import Foundation

/// Recipes on disk. All access goes through one queue.
final class RecipeStore: @unchecked Sendable {
    private let queue = DispatchQueue(label: "recipes.store")
    private let file: URL
    private var recipes: [UUID: Recipe] = [:]
    private var words: [String: Set<UUID>] = [:]
    weak var list: RecipeListModel?

    init(file: URL) {
        self.file = file
    }

    func all() async throws -> [Recipe] {
        try await withCheckedThrowingContinuation { done in
            queue.async {
                done.resume(with: Result {
                    if self.recipes.isEmpty, let data = try? Data(contentsOf: self.file) {
                        let saved = try JSONDecoder().decode([Recipe].self, from: data)
                        self.recipes = Dictionary(uniqueKeysWithValues: saved.map { ($0.id, $0) })
                    }
                    return self.recipes.values.sorted { $0.title < $1.title }
                })
            }
        }
    }

    func save(_ changed: [Recipe]) async throws {
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
            queue.async {
                done.resume(with: Result {
                    for recipe in changed { self.recipes[recipe.id] = recipe }
                    try JSONEncoder().encode(Array(self.recipes.values)).write(to: self.file, options: .atomic)
                    self.indexWords()
                })
            }
        }
        await list?.load()
    }

    /// How many recipes use a word.
    func count(using word: String) -> Int {
        queue.sync { words[word.lowercased()]?.count ?? 0 }
    }

    private func indexWords() {
        words = [:]
        for recipe in recipes.values {
            for word in recipe.steps.lowercased().split(separator: " ") {
                words[String(word), default: []].insert(recipe.id)
            }
        }
    }
}
