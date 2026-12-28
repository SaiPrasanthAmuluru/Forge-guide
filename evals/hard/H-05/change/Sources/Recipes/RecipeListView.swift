import SwiftUI

struct RecipeListView: View {
    let model: RecipeListModel
    @State private var word = ""

    var body: some View {
        List(model.recipes) { recipe in
            RecipeRow(recipe: recipe)
        }
        .searchable(text: $word)
        .onChange(of: word) { model.searchChanged(to: word) }
        .overlay { if model.importing { ProgressView("Adding recipes") } }
        .safeAreaInset(edge: .bottom) { if !word.isEmpty { Text("\(model.matches) recipes") } }
        .task { await model.load() }
    }
}

struct RecipeRow: View {
    let recipe: Recipe
    @AppStorage("favourites") private var favourites = ""

    var body: some View {
        HStack {
            Text(recipe.title)
            Spacer()
            Button(isFavourite ? "Remove star" : "Add star", action: toggle)
        }
    }

    private var isFavourite: Bool {
        favourites.contains(recipe.id.uuidString)
    }

    private func toggle() {
        if isFavourite {
            favourites = favourites.replacingOccurrences(of: recipe.id.uuidString, with: "")
        } else {
            favourites += recipe.id.uuidString
        }
    }
}
