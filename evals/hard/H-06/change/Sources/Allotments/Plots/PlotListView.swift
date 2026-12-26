import SwiftUI

struct PlotListView: View {
    @Bindable var model: PlotListModel

    var body: some View {
        List(model.shown) { plot in
            LabeledContent(plot.number, value: plot.holder?.name ?? "Free")
        }
        .searchable(text: $model.search)
        .overlay { if let message = model.message { Text(message) } }
        .task { await model.load() }
    }
}
