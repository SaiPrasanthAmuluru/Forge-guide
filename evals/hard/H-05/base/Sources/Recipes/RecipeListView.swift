import SwiftUI

struct RecipeListView: View {
    let model: RecipeListModel

    var body: some View {
        List(model.recipes) { recipe in
            Text(recipe.title)
        }
        .task { await model.load() }
    }
}
