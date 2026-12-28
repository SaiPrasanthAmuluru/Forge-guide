import SwiftUI

struct RatingView: View {
    let recipe: Recipe
    let address: URL
    @State private var stars = 0
    @State private var failed = false

    var body: some View {
        VStack {
            Stepper("\(stars) stars", value: $stars, in: 0...5)
            Button("Send") { Task { await send() } }
            if failed { Text("The rating was not sent.") }
        }
    }

    private func send() async {
        var request = URLRequest(url: address.appending(path: "recipes/\(recipe.id)/rating"))
        request.httpMethod = "PUT"
        request.httpBody = Data("\(stars)".utf8)
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            failed = (response as? HTTPURLResponse)?.statusCode != 200
        } catch {
            failed = true
        }
    }
}
