import Foundation

struct RecipeServer: Sendable {
    let address: URL

    func send(_ recipe: Recipe) async throws {
        var request = URLRequest(url: address.appending(path: "recipes/\(recipe.id)"))
        request.httpMethod = "PUT"
        request.httpBody = try JSONEncoder().encode(recipe)
        let (_, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
    }
}
